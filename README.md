# HelloID-Conn-Prov-Source-Presentis-Employees

> [!NOTE]
> Students (leerlingen) are imported with the separate connector [HelloID-Conn-Prov-Source-Presentis-Students](https://github.com/Tools4everBV/HelloID-Conn-Prov-Source-Presentis-Students).

> [!IMPORTANT]
> This repository contains the connector and configuration code only. The implementer is responsible for acquiring the connection details such as client ID and client secret. You might even need to sign a contract or agreement with the supplier before implementing this connector. Please contact the client's application manager to coordinate the connector requirements.

<p align="center">
  <img src="https://www.tools4ever.nl/connector-logos/presentis-logo.png">
</p>

## Table of contents

- [HelloID-Conn-Prov-Source-Presentis-Employees](#helloid-conn-prov-source-presentis-employees)
  - [Table of contents](#table-of-contents)
  - [Introduction](#introduction)
  - [Getting started](#getting-started)
    - [Connection settings](#connection-settings)
    - [Prerequisites](#prerequisites)
    - [Remarks](#remarks)
  - [Setup the connector](#setup-the-connector)
  - [Getting help](#getting-help)
  - [HelloID docs](#helloid-docs)

## Introduction

_HelloID-Conn-Prov-Source-Presentis-Employees_ is a _source_ connector. Presentis provides a set of REST APIs that allow you to programmatically interact with its data. The `persons.ps1` script imports employees (personen) with a contract per school location.

The connector uses the API endpoints listed below. All list endpoints are paged with `skip` and `limit` (400 records per page).

| Endpoint                   | Description                   |
| -------------------------- | ----------------------------- |
| `/schoollocaties`          | All school locations          |
| `/personen?schoollocatie=` | Employees per school location |

The API base URL depends on the selected environment:

| Environment | OAuth URL                                     | API URL                                |
| ----------- | --------------------------------------------- | -------------------------------------- |
| Production  | `https://oauth.presentis.nl/oauth2/token`     | `https://api.presentis.nl/rest/v1`     |
| Test        | `https://oauthtest.presentis.nl/oauth2/token` | `https://apitest.presentis.nl/rest/v1` |

## Getting started

### Connection settings

The following settings are required to connect to the API.

| Setting      | Description                                                                                                                          | Mandatory |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------ | --------- |
| ClientId     | The client ID (shown as UserName) to connect to the API, including the curly brackets, e.g. `{00000000-0000-0000-0000-000000000000}` | Yes       |
| ClientSecret | The client secret to connect to the API                                                                                              | Yes       |
| Environment  | Choose between the production and the test environment                                                                               | Yes       |
| IsDebug      | When toggled, debug logging will be displayed                                                                                        | No        |

### Prerequisites

- A client ID and client secret for the Presentis API (OAuth client credentials), with read access to the endpoints listed above.

> [!NOTE]
> Enter the client ID including the curly brackets around the ID, e.g. `{00000000-0000-0000-0000-000000000000}`. Without the brackets the token request fails.

### Remarks

#### Contracts

Each employee gets one contract per school location the employee is returned for by `/personen`:

| ContractType    | Source      | ExternalId                                    | Description                                                                                       |
| --------------- | ----------- | --------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| `schoollocatie` | `/personen` | `schoollocatie-<persoonid>-<schoollocatieid>` | The employee at a school location, with all fields of the persoon record of that school location. |

The contracts are enhanced with the school location, prefixed with `schoollocatie_` (e.g. `schoollocatie_omschrijving`). When the school location is not found, the prefixed fields are not available on the contract.

#### Employees at multiple school locations

Employees are retrieved per school location. An employee linked to more than one location is imported as one person, with a contract for each location. The school location is available on the contracts, not on the person.

#### Fields to verify with real data

> [!IMPORTANT]
> This version has not been tested with real data yet, and no API documentation of the `/personen` endpoint was available. Only `persoonid`, `voornaam` and `achternaam` are known fields. When implementing, check the raw data in HelloID and extend the mapping:
> - Does `/personen` return start and end dates (e.g. of the employment)? Then map them to the contract `StartDate` and `EndDate`. Without dates the contracts are always active.
> - Does `/personen` return a function, role or email address? Then use them for `Title` and the person fields.
> - The person fields should not change between imports. The person is taken from one of the `/personen` records, and fields can differ per school location.

#### Performance

All data is retrieved first: school locations once, and employees once per school location. The number of API calls depends on the number of school locations and not on the number of employees. Afterwards the persons and contracts are created from this data and exported to HelloID.

#### Mapping

The `mapping.json` contains a basic mapping for `persons.ps1`, to be extended with the requirements of the customer:

| HelloID field                     | Source                                                     |
| --------------------------------- | ---------------------------------------------------------- |
| `ExternalId`                      | `persoonid`                                                |
| `Name.GivenName`, `Name.NickName` | `voornaam`                                                 |
| `Name.FamilyName`                 | `achternaam`                                               |
| `Name.Convention`                 | `B` (fixed)                                                |
| Contract `ExternalId`             | `ExternalId`                                               |
| `Department`                      | `schoollocatieid` / `schoollocatie_omschrijving`           |
| `Title`                           | `Medewerker` (fixed, replace when a function field exists) |
| `Type.Code` / `Type.Description`  | `ContractType`                                             |

## Setup the connector

1. Add a new source system in HelloID and select the PowerShell connector.
2. Paste the contents of `persons.ps1` as the person import script.
3. Configure the connection settings using `configuration.json`.
4. Import `mapping.json` and adjust the mapping as required.

For more information on configuring a HelloID PowerShell source system, see the [HelloID documentation](https://docs.helloid.com/en/provisioning/source-systems/powershell-source-systems.html).

## Getting help

> [!TIP]
> _For more information on how to configure a HelloID PowerShell connector, please refer to our [documentation](https://docs.helloid.com/en/provisioning/source-systems/powershell-source-systems.html) pages_.

## HelloID docs

The official HelloID documentation can be found at: https://docs.helloid.com/
