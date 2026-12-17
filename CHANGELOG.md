# Change Log

All notable changes to this project will be documented in this file. The format is based on [Keep a Changelog](https://keepachangelog.com), and this project adheres to [Semantic Versioning](https://semver.org).

## [2.0.0] - 2026-12-17

### Breaking changes
- Repository renamed to `HelloID-Conn-Prov-Source-Presentis-Employees` and contains the employees import only. The students import (`students.ps1`) moved to [HelloID-Conn-Prov-Source-Presentis-Students](https://github.com/Tools4everBV/HelloID-Conn-Prov-Source-Presentis-Students).
- `persons.ps1` now creates a contract per school location (`schoollocatie-<persoonid>-<schoollocatieid>`) with the school location as prefixed fields (`schoollocatie_omschrijving`). Employees linked to multiple school locations are merged into one person.
- The person-level fields `SchoollocatieId` and `SchoollocatieOmschrijving` are removed; the school location is available on the contracts.
- `DisplayName` now includes the `ExternalId`: `<voornaam> <achternaam> (<persoonid>)`.
- `mapping.json` replaced by a mapping for employees.

### Changed
- Structure, logging and error handling of `persons.ps1` aligned with the students import: all data is queried first (one try/catch per source), then the persons are enhanced and exported.
- Errors now stop the import (`throw`).
- Readme rewritten for the employees import.

### Removed
- `students.ps1`.

## [1.0.0] - 2026-12-16

### Breaking changes
- Contracts now have a unique `ExternalId` (`inschrijving-<leerlingid>-<schoollocatieid>`, `klas-<leerlingklasid>`, `cursus-<leerlingcursusid>`). Existing contracts in HelloID will be replaced by contracts with the new `ExternalId`.
- Related data on the contracts is now available as prefixed fields: `schoollocatieOmschrijving` is replaced by `schoollocatie_omschrijving`, `klasomschrijving` by `klas_omschrijving` and `cursusomschrijving` by `cursus_omschrijving`. `schoollocatieId` is replaced by `schoollocatieid`.
- The person-level fields `SchoollocatieId` and `SchoollocatieOmschrijving` are removed. A student can be enrolled at multiple school locations; the school location is available on the contracts.
- `DisplayName` now includes the `ExternalId`: `<voornaam> <achternaam> (<leerlingid>)`.
- The source mapping must be updated to the new `mapping.json`.

### Added
- `CHANGELOG.md` to document all notable changes going forward.
- GitHub workflows `createRelease.yaml` (create a release based on `CHANGELOG.md`) and `verifyChangelog.yaml` (verify that `CHANGELOG.md` is updated in a pull request).
- `klas` and `cursus` contracts contain all fields returned by Presentis (e.g. `iltcode`, `leerjaar`, `schooljaar`).
- Students enrolled at multiple school locations are merged into one person, with an `inschrijving` contract per school location.
- Complex mappings for `StartDate` and `EndDate` that convert the Presentis `yyyyMMdd` dates per `ContractType`. An empty date or `00000000` results in an empty date.
- Mapping for `Department` (school location), `Title` (class or course, with fallback on the code when the description is empty) and `Type` (`ContractType`).

### Changed
- `leerlingklassen` and `leerlingcursussen` are retrieved once per school location instead of once per student, to prevent a time-out of the import with a large number of students.
- Structure, logging and error handling of `students.ps1` aligned with the other source connectors: all data is queried first (one try/catch per source), then the persons are enhanced and exported.
- Errors now stop the import (`throw`) instead of writing an error and continuing.
- Description of the `ClientId` configuration field: the client ID must include the curly brackets.
- Readme updated with the endpoints, contracts, mapping and remarks, and renamed from `readme.md` to `README.md`.
- Reference to the forum removed from the readme.

### Known limitations
- `persons.ps1` is not updated yet.

## [0.5.1-beta] - 2024-09-23

### Fixed
- Use the `acces_token` property of the token response and the result property of the API responses for data retrieval.

### Changed
- Readme updated.

## [0.5.0-beta] - 2023-08-21

### Added
- Initial connector (`students.ps1` and `persons.ps1`).
