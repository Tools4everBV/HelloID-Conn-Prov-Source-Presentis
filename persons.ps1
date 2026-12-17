#####################################################
# HelloID-Conn-Prov-Source-Presentis-Employees
#
# Version: 2.0.0
#####################################################
$c = $configuration | ConvertFrom-Json

# Set debug logging
switch ($($c.IsDebug)) {
    $true { $VerbosePreference = 'Continue' }
    $false { $VerbosePreference = 'SilentlyContinue' }
}
$InformationPreference = "Continue"
$WarningPreference = "Continue"

if ($c.Environment -eq "Test") {
    $Script:AuthenticationUri = "https://oauthtest.presentis.nl/oauth2/token"
    $Script:BaseUri = "https://apitest.presentis.nl/rest/v1"
}
else {
    $Script:AuthenticationUri = "https://oauth.presentis.nl/oauth2/token"
    $Script:BaseUri = "https://api.presentis.nl/rest/v1"
}

#region functions
function Resolve-PresentisError {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [object]
        $ErrorObject
    )
    process {
        $httpErrorObj = [PSCustomObject]@{
            ScriptLineNumber = $ErrorObject.InvocationInfo.ScriptLineNumber
            Line             = $ErrorObject.InvocationInfo.Line
            ErrorDetails     = $ErrorObject.Exception.Message
            FriendlyMessage  = $ErrorObject.Exception.Message
        }
        if (-not [string]::IsNullOrEmpty($ErrorObject.ErrorDetails.Message)) {
            $httpErrorObj.ErrorDetails = $ErrorObject.ErrorDetails.Message
        }
        elseif ($ErrorObject.Exception.GetType().FullName -eq 'System.Net.WebException') {
            if ($null -ne $ErrorObject.Exception.Response) {
                $streamReaderResponse = [System.IO.StreamReader]::new($ErrorObject.Exception.Response.GetResponseStream()).ReadToEnd()
                if (-not [string]::IsNullOrEmpty($streamReaderResponse)) {
                    $httpErrorObj.ErrorDetails = $streamReaderResponse
                }
            }
        }
        $httpErrorObj.FriendlyMessage = $httpErrorObj.ErrorDetails
        Write-Output $httpErrorObj
    }
}

function Invoke-PresentisWebRequestList {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [string]
        $Uri,

        [Parameter(Mandatory)]
        [string]
        $ResultProperty
    )
    # The Presentis API uses paging with skip and limit
    $skip = 0
    $limit = 400
    $returnValue = [System.Collections.Generic.List[object]]::new()

    do {
        $splatParams = @{
            Uri         = "$($Uri)skip=$($skip)&limit=$($limit)"
            Method      = 'GET'
            ContentType = 'application/json'
            Headers     = $Script:AuthenticationHeaders
        }
        $result = Invoke-RestMethod @splatParams -Verbose:$false

        $resultCount = 0
        if ($null -ne $result.$ResultProperty) {
            $returnValue.AddRange($result.$ResultProperty)
            $resultCount = @($result.$ResultProperty).Count
        }
        $skip += $limit
    } while ($resultCount -eq $limit)

    Write-Verbose "Successfully queried data from '$($Uri)'. Result count: $($returnValue.Count)"

    return $returnValue
}

function Add-PrefixedProperties {
    # Adds all properties of the source object to the target object, prefixed with the given prefix
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [object]
        $Target,

        [Parameter(Mandatory)]
        [object]
        $Source,

        [Parameter(Mandatory)]
        [string]
        $Prefix
    )
    foreach ($property in $Source.PsObject.Properties) {
        $Target | Add-Member -MemberType NoteProperty -Name ($Prefix + $property.Name) -Value $property.Value -Force
    }
}
#endregion functions

Write-Information "Starting employee import. Base URI: $($Script:BaseUri)"

# Create access token
try {
    $actionMessage = "creating access token at [$($Script:AuthenticationUri)]"

    $splatAccessTokenParams = @{
        Uri     = $Script:AuthenticationUri
        Method  = 'POST'
        Headers = @{
            'content-type'  = 'application/json'
            'grant_type'    = 'CLIENT_CREDENTIALS'
            'client_id'     = $c.ClientId
            'client_secret' = $c.ClientSecret
        }
    }
    $accessToken = Invoke-RestMethod @splatAccessTokenParams -Verbose:$false

    # Presentis returns the token as 'acces_token'
    if ([string]::IsNullOrEmpty($accessToken.acces_token)) {
        throw "No access token returned. Please check the ClientId (including curly brackets) and ClientSecret"
    }

    $Script:AuthenticationHeaders = @{
        Authorization = "Bearer $($accessToken.acces_token)"
    }

    Write-Information "Successfully created access token"
}
catch {
    $ex = $PSItem
    if ($($ex.Exception.GetType().FullName -eq 'Microsoft.PowerShell.Commands.HttpResponseException') -or
        $($ex.Exception.GetType().FullName -eq 'System.Net.WebException')) {
        $errorObj = Resolve-PresentisError -ErrorObject $ex
        $auditMessage = "Error $($actionMessage). Error: $($errorObj.FriendlyMessage)"
        $warningMessage = "Error at Line [$($errorObj.ScriptLineNumber)]: $($errorObj.Line). Error: $($errorObj.ErrorDetails)"
    }
    else {
        $auditMessage = "Error $($actionMessage). Error: $($ex.Exception.Message)"
        $warningMessage = "Error at Line [$($ex.InvocationInfo.ScriptLineNumber)]: $($ex.InvocationInfo.Line). Error: $($ex.Exception.Message)"
    }

    Write-Warning $warningMessage

    throw $auditMessage
}

# Query schoollocaties
try {
    $actionMessage = "querying schoollocaties at [$($Script:BaseUri)/schoollocaties]"

    $schoollocatiesList = Invoke-PresentisWebRequestList -Uri "$($Script:BaseUri)/schoollocaties?" -ResultProperty "schoollocaties"

    # Group by schoollocatieid
    $schoollocatiesGrouped = $schoollocatiesList | Group-Object schoollocatieid -AsHashTable -AsString

    Write-Information "Successfully queried schoollocaties. Result: $(@($schoollocatiesList).Count)"
}
catch {
    $ex = $PSItem
    if ($($ex.Exception.GetType().FullName -eq 'Microsoft.PowerShell.Commands.HttpResponseException') -or
        $($ex.Exception.GetType().FullName -eq 'System.Net.WebException')) {
        $errorObj = Resolve-PresentisError -ErrorObject $ex
        $auditMessage = "Error $($actionMessage). Error: $($errorObj.FriendlyMessage)"
        $warningMessage = "Error at Line [$($errorObj.ScriptLineNumber)]: $($errorObj.Line). Error: $($errorObj.ErrorDetails)"
    }
    else {
        $auditMessage = "Error $($actionMessage). Error: $($ex.Exception.Message)"
        $warningMessage = "Error at Line [$($ex.InvocationInfo.ScriptLineNumber)]: $($ex.InvocationInfo.Line). Error: $($ex.Exception.Message)"
    }

    Write-Warning $warningMessage

    throw $auditMessage
}

# Query personen per schoollocatie
try {
    $personenList = [System.Collections.Generic.List[object]]::new()

    foreach ($schoollocatie in $schoollocatiesList) {
        $schoollocatieId = $schoollocatie.schoollocatieid

        $actionMessage = "querying personen at [$($Script:BaseUri)/personen] for schoollocatie [$($schoollocatieId)]"
        $personen = Invoke-PresentisWebRequestList -Uri "$($Script:BaseUri)/personen?schoollocatie=$($schoollocatieId)&" -ResultProperty "personen"
        if ($null -ne $personen) {
            # Add schoollocatieid as linking key, a persoon can be linked to multiple schoollocaties
            $personen | Add-Member -MemberType NoteProperty -Name "schoollocatieid" -Value $schoollocatieId -Force
            $personenList.AddRange(@($personen))
        }
    }

    # Make sure persons are unique, a persoon linked to multiple schoollocaties is returned for each schoollocatie
    $persons = $personenList | Where-Object { $null -ne $_.persoonid } | Sort-Object persoonid -Unique

    # Group personen per schoollocatie by persoonid
    $personenGrouped = $personenList | Where-Object { $null -ne $_.persoonid } | Group-Object persoonid -AsHashTable -AsString

    Write-Information "Successfully queried personen. Result: $(@($persons).Count) unique of $($personenList.Count) records"
}
catch {
    $ex = $PSItem
    if ($($ex.Exception.GetType().FullName -eq 'Microsoft.PowerShell.Commands.HttpResponseException') -or
        $($ex.Exception.GetType().FullName -eq 'System.Net.WebException')) {
        $errorObj = Resolve-PresentisError -ErrorObject $ex
        $auditMessage = "Error $($actionMessage). Error: $($errorObj.FriendlyMessage)"
        $warningMessage = "Error at Line [$($errorObj.ScriptLineNumber)]: $($errorObj.Line). Error: $($errorObj.ErrorDetails)"
    }
    else {
        $auditMessage = "Error $($actionMessage). Error: $($ex.Exception.Message)"
        $warningMessage = "Error at Line [$($ex.InvocationInfo.ScriptLineNumber)]: $($ex.InvocationInfo.Line). Error: $($ex.Exception.Message)"
    }

    Write-Warning $warningMessage

    throw $auditMessage
}

try {
    $actionMessage = "enhancing and exporting person objects to HelloID"

    # Set counter to keep track of actual exported person objects
    $exportedPersons = 0

    # Enhance the persons model with required properties
    $persons | Add-Member -MemberType NoteProperty -Name "ExternalId" -Value $null -Force
    $persons | Add-Member -MemberType NoteProperty -Name "DisplayName" -Value $null -Force
    $persons | Add-Member -MemberType NoteProperty -Name "Contracts" -Value $null -Force

    $persons | ForEach-Object {
        # Set required fields for HelloID
        $_.ExternalId = "$($_.persoonid)"
        $_.DisplayName = "$("$($_.voornaam) $($_.achternaam)".Trim()) ($($_.ExternalId))"

        $contractsList = [System.Collections.Generic.List[object]]::new()

        # Create contract object(s) based on personen per schoollocatie, linking key is persoonid
        $personenPerSchoollocatie = $null
        if ($null -ne $personenGrouped) {
            $personenPerSchoollocatie = $personenGrouped["$($_.persoonid)"]
        }
        if ($null -ne $personenPerSchoollocatie) {
            foreach ($persoon in $personenPerSchoollocatie) {
                # The contract contains all fields of the persoon record of this schoollocatie
                $contractObject = $persoon | Select-Object -Property * -ExcludeProperty ExternalId, DisplayName, Contracts
                $contractObject | Add-Member -MemberType NoteProperty -Name "ExternalId" -Value "schoollocatie-$($persoon.persoonid)-$($persoon.schoollocatieid)" -Force
                $contractObject | Add-Member -MemberType NoteProperty -Name "ContractType" -Value "schoollocatie" -Force

                # Enhance contract with schoollocatie for extra information, such as: omschrijving
                $schoollocatie = $null
                if ($null -ne $schoollocatiesGrouped) {
                    $schoollocatie = $schoollocatiesGrouped["$($persoon.schoollocatieid)"]
                }
                if ($null -ne $schoollocatie) {
                    # In case multiple are found with the same ID, we always select the first one in the array
                    $schoollocatie = $schoollocatie | Select-Object -First 1
                    Add-PrefixedProperties -Target $contractObject -Source $schoollocatie -Prefix "schoollocatie_"
                }

                $contractsList.Add($contractObject)
            }
        }

        # Add Contracts to person
        $_.Contracts = $contractsList

        # Remove schoollocatieid from person, a persoon can be linked to multiple schoollocaties, the schoollocatie is available on the contracts
        $_.PSObject.Properties.Remove('schoollocatieid')

        # Sanitize and export the json
        $person = $_ | ConvertTo-Json -Depth 10
        $person = $person.Replace("._", "__")

        Write-Output $person

        # Updated counter to keep track of actual exported person objects
        $exportedPersons++
    }

    Write-Information "Successfully enhanced and exported person objects to HelloID. Result count: $($exportedPersons)"
    Write-Information "Employee import completed"
}
catch {
    $ex = $PSItem
    if ($($ex.Exception.GetType().FullName -eq 'Microsoft.PowerShell.Commands.HttpResponseException') -or
        $($ex.Exception.GetType().FullName -eq 'System.Net.WebException')) {
        $errorObj = Resolve-PresentisError -ErrorObject $ex
        $auditMessage = "Error $($actionMessage). Error: $($errorObj.FriendlyMessage)"
        $warningMessage = "Error at Line [$($errorObj.ScriptLineNumber)]: $($errorObj.Line). Error: $($errorObj.ErrorDetails)"
    }
    else {
        $auditMessage = "Error $($actionMessage). Error: $($ex.Exception.Message)"
        $warningMessage = "Error at Line [$($ex.InvocationInfo.ScriptLineNumber)]: $($ex.InvocationInfo.Line). Error: $($ex.Exception.Message)"
    }

    Write-Warning $warningMessage

    throw $auditMessage
}
