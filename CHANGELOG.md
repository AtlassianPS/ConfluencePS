# Change Log

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](http://keepachangelog.com/),
and this project adheres to [Semantic Versioning](http://semver.org/).

## Unreleased

### Added

- `Set-ConfluenceInfo` accepts the custom domain of a Confluence Cloud site and then uses the Atlassian API gateway (#293, @lipkau).

### Changed

- Adopt the shared alpha/beta release route with optional source branch selection, exact candidate validation, and explicit major authorization.
- Migrated build and test tooling to AtlassianPS.Standards 0.5.0 and Pester 6.2.0. Test headers accept Pester 6.2.0 through the 6.x line (AtlassianPS/AtlassianPS#12, @lipkau).
- On Confluence Cloud, the properties of pages, spaces and attachments that the REST API v2 does not provide are empty: `Version.FriendlyWhen`, everything about a user except `UserKey`, everything about an icon except `Path`, and everything about ancestors and the homepage of a space except `ID`.
- On Confluence Cloud, `Get-ConfluencePage -SpaceKey` and `-Space` return only the direct parent in `Ancestors`.
- On Confluence Cloud, removing pages and attachments is retried when the server answers with `409 Conflict`, as it does shortly after an upload.
- On Confluence Cloud, API tokens with scopes need the granular scopes listed in `about_ConfluencePS_Authentication`.

### Fixed

- Fixed `410 Gone` errors on Confluence Cloud by using the REST API v2 for pages, child pages, spaces, and for reading labels and attachments and removing attachments (#293, @lipkau).

## v2.5.2 - 2026-08-24

### Changed

* Standardized lint, unit, and integration test execution on Pester 5.9.x, using 5.9.0 as the clean-install baseline and 5.9.999 as the upper compatibility bound (#260, @lipkau).

## v2.5.1 - 2026-08-24

### Added

- Added Confluence Data Center integration-test infrastructure: `docker-compose.yml` (moveworkforward `atlas-run-standalone` image), `Tools/Wait-ConfluenceServer.ps1`, and `StartConfluenceDocker` / `StopConfluenceDocker` build tasks.
- Added `.github/workflows/integration_tests.yml` with parallel Cloud and Dockerized Data Center tracks (nightly schedule + manual dispatch input).
- Added `ConvertTo-ConfluenceStorageFormat -AsPlainText` to publish literal text containing wiki markup characters without Confluence converting them to links, mentions, or macros (#178, [@empty03]).
- Added `Get-ConfluenceServerInformation` to expose Confluence system information and deployment type.

### Changed

- Documented how to authenticate to Confluence Cloud with an Atlassian account email address and API token, including a dedicated authentication about topic (#203, #248, [@lipkau]).
- Migrated `Tools/setup.ps1` and `Tools/update.dependencies.ps1` to shared `AtlassianPS.Standards` bootstrap/update commands with deterministic standards-version resolution from `Tools/build.requirements.psd1`.
- Replaced legacy PSDepend hashtable dependencies with pinned array requirements and aligned workflow setup action usage to the pinned standards action release.
- `Set-ConfluencePage` now forwards `Version.Message` for `-InputObject` / pipeline updates when provided (#207, #231, [@JoseAPortilloJSC])
- CI smoke tests now run the dedicated `Smoke` integration tag and fail fast when required Confluence Cloud integration settings are missing.
- `integration_tests.yml` now runs real Cloud and Data Center integration jobs (instead of a scaffold marker), matching the JiraPS track model.
- Integration test setup now follows the JiraPS `.env.example` model, including automatic `.env` loading and explicit Cloud (`CONFLUENCE_CLOUD_URL`, `ATLASSIAN_CLOUD_USER`, `ATLASSIAN_CLOUD_PAT`) vs DataCenter (`CI_CONFLUENCE_*`) track variable contracts.

### Fixed

- `Get-ConfluenceAttachmentFile` now preserves attachment download URLs when server information is unavailable, restoring Data Center attachment downloads in the Dockerized integration track.
- `Get-ConfluenceSpace` no longer requests unused space label metadata, avoiding HTTP 500 responses from Confluence Data Center 8.9.x when listing spaces (#214)
- `Get-ConfluencePage -Label` now quotes label values in generated CQL so labels containing hyphens are accepted by Confluence (#175, #185, [@ehrenfeu])
- Fixed pagination so GET filters such as `spaceKey` and `title` are preserved when requesting follow-up pages (#157).
- `Get-ConfluencePage -Label` now returns only current pages by default and supports `-Status` to request one or more page statuses (#213)
- `Invoke-Method` now handles JSON payloads with duplicate key casing (for example `subType` and `subtype`) without failing parsing (#216, [@codethief])
- Fixed `-PersonalAccessToken` authentication on PowerShell 6+ by forwarding it as a bearer authorization header (#208, #209, [@sebmaurer])
- Fixed Confluence Cloud attachment downloads on PowerShell 6+ by preserving authorization across Atlassian download redirects.
- `Set-ConfluenceInfo` now preserves configured defaults when called from inside another function (#199, [@lipkau]).

### Fixed

- Fixed `-Label` parsing for the Get-ConfluencePage cmdlet (#193 [@claudiospizzi])
* Centralized release planning and publication in the reusable AtlassianPS.Standards workflow.

## v2.5.0 - 2019-03-27

### Added

- Added support for authenticating with X509Certificate (#164, [@ritzcrackr])

### Fixed

- Conversion of pageID attribute of Attachments to `[Int]` (#166, [@lipkau])
- Fixed generation of headers in tables when using `ConvertTo-ConfluenceTable` (#163, [@lipkau])

## [2.4] 2018-12-12

### Added

- Added `-Vertical` to `ConvertTo-Table` (#148, [@brianbunke])
- Added support for TLS1.2 (#155, [@lipkau])

### Changed

- Changed productive module files to be compiled into single `.psm1` file (#133, [@lipkau])
- Fixed `ConvertTo-Table` for empty cells (#144, [@FelixMelchert])
- Changed CI/CD pipeline from AppVeyor to Azure DevOps (#150, [@lipkau])
- Fixed trailing slash in ApiURi parameter (#153, [@lipkau])

## [2.3] 2018-03-22

### Added

- custom object type for Attachments: `ConfluencePS.Attachment` (#123, [@JohnAdders][])
- `Add-Attachment`: upload a file to a page (#123, [@JohnAdders][])
- `Get-Attachment`: list all attachments of a page (#123, [@JohnAdders][])
- `Get-AttachmentFile`: download an attachment to the local disc (#123, [@JohnAdders][])
- `Remove-Attachment`: remove an attachment from a page (#123, [@JohnAdders][])
- `Set-Attachment`: update an attachment of a page (#123, [@JohnAdders][])
- `-InFile` to `Invoke-Method` for uploading of files with `form-data` (#130, [@lipkau][])
- full support for PowerShell Core (`pwsh`) (#119, [@lipkau][])
- AppVeyor tests on PowerShell v6 (Linux) (#119, [@lipkau][])
- AppVeyor tests on PowerShell v6 (Windows) (#119, [@lipkau][])

### Changed

- Made `Invoke-Method` public (#130, [@lipkau][])
- Moved Online Help of cmdlets to the homepage (#130, [@lipkau][])
- Updated help for contributing to the project (#130, [@lipkau][])
- Documentation for the custom classes of the module (#107, [@lipkau][])
- Tests now run from `./Release` Path (#99, [@lipkau][])
- Have the Build script to "compile" the functions into the psm1 file (enhances performance) (#119, [@lipkau][])
- Have a zip file deploy as artifact of the release (#90, [@lipkau][])

## [2.2] - 2018-01-01

### Added

- Automatic deployment of documentation to website (#120, [@lipkau][])
- New parameter `-Query` to `Get-Page` for complex searches (#106, [@lipkau][])
- Documentation for the custom classes of the module (#107, [@lipkau][])
- Added full support for PowerShell Core (`pwsh`) (#119, [@lipkau][])

### Changed

- Fixed encoding of Unicode chars (#101, [@lipkau][])
- Require necessary Assembly for HttpUtility (#102, [@lipkau][])

## [2.1] - 2017-11-01

### Changed

- Shows a warning when the server requires a CAPTCHA for the authentication (#91, [@lipkau][])
- Custom classes now print relevant data in `ToString()` (#92, [@lipkau][])

## [2.0] - 2017-08-17

A new major version! ConfluencePS has been totally refactored to introduce new features and greatly improve efficiency.

"A new major version" means limited older functionality was intentionally broken. In addition, there are a ton of good changes, so some big picture notes first:

- All functions changed from "Wiki" prefix to "Confluence", like `Get-ConfluencePage`
  - But the module accommodates for any prefix you want, e.g. `Import-Module ConfluencePS -Prefix Wiki`
- Functions changed or removed:
  - `Get-WikiLabelApplied` [removed; functionality added to `Get-ConfluencePage -Label foo`]
  - `Get-WikiPageLabel` > `Get-ConfluenceLabel`
  - `New-WikiLabel` > `Add-ConfluenceLabel`
- `Get-*` functions now support paging, and defining your preferred page size
- `-Limit` and `-Expand` parameters were removed from functions
  - With paging implementation, modifying the returned object limit isn't necessary
  - And allows for richer objects to be returned by default
- `-ApiUri` and `-Credential` parameters added to every function
  - This is useful if you have more than one Confluence instance
  - `Set-ConfluenceInfo` now defines `ApiUri` and `Credential` defaults for the current session
  - And you can override any single function:
  - `Get-ConfluenceSpace -ApiUri 'https://wiki2.example.com' -Credential (Get-Credential)`
- All functions now output custom object types, like `[ConfluencePS.Page]`
  - Allows for returning more object properties...
  - ...and only displaying the most relevant in the default output
  - Also enables a much improved pipeline flow
  - This behavior removed the need for the `-Expand` parameter
- Private functions are leveraged heavily to reduce repeat code
  - `Invoke-Method` is the most prominent example

If you like drinking from the fire hose, here's [everything we closed for 2.0], because we probably forgot to list something here. Otherwise, read on for summarized details.

### Added

- All `Get-*` functions now support paging
- `-ApiUri` and `-Credential` parameters added to functions
  - `Set-ConfluenceInfo` behavior is mostly unchanged (see below)
- Objects returned are now custom typed, like `[ConfluencePS.Page]`
  - Try piping ConfluencePS objects into `Format-List *` to see all properties

### Changed

- Function prefix defaults to "Confluence" instead of "Wiki" (`Get-ConfluenceSpace`)
  - If you like "Wiki", you can `Import-Module ConfluencePS -Prefix Wiki`
- `Add-ConfluenceLabel`
  - Name used to be `New-WikiLabel`
  - The "Add" verb better reflects the function's behavior
- `Get-ConfluenceChildPage`
  - Default behavior returns only immediate child pages. Which also means...
  - Added `-Recurse` to return all pages below the given page, not just immediate child objects
    - NOTE: Recurse is not available in on-premise installs right now, only Atlassian cloud instances
  - `-ParentID` > `-PageID`
- `Get-ConfluenceLabel`
  - Name used to be `Get-WikiPageLabel`
  - Now returns `[ConfluencePS.ContentLabelSet]` objects
    - Which are relationships of `[ConfluencePS.Label]` & `[ConfluencePS.Page]` objects
- `Get-ConfluencePage`
  - `Get-ConfluencePage` (with no parameters) doesn't work anymore
    - With paging supported, this would be a ton of pages
    - `Get-ConfluenceSpace | Get-ConfluencePage` still works, if you really need it
  - Now returns `[ConfluencePS.Page]` objects
  - New `-Label` parameter filters returned pages by applied label(s)
  - New `-Space` parameter accepts Space objects
- `Get-ConfluenceSpace`
  - Now returns `[ConfluencePS.Space]` objects
  - `-Key` renamed to `-SpaceKey` ("Key" still works as an alias)
  - `-Name` parameter removed
- `New-ConfluencePage`
  - New `-Parent` parameter accepts Page objects
  - New `-Space` parameter accepts Space objects
- `New-ConfluenceSpace`
  - `-Key` renamed to `-SpaceKey` ("Key" still works as an alias)
- `Set-ConfluenceInfo`
  - Now adds the URI/Credential to `$PSDefaultParameterValues`
    - `-ApiUri` & `-Credential` parameters now exist on every function
    - `Set-ConfluenceInfo` defines their defaults for the current session
    - Meaning they could still be overwritten on any single command
  - No longer automatically prompts for credentials if `-Credential` is absent
    - Allows for anonymous authentication to public instances
  - New `-PromptCredentials` parameter displays a `Get-Credential` dialog while connecting
  - New `-PageSize` parameter optionally defines default page size for the session
- `Set-ConfluencePage`
  - Now returns `[ConfluencePS.Page]` objects
  - `-CurrentVersion` parameter removed (determined and incremented automatically now)
  - New `-Parent` parameter accepts Page objects

### Removed

- `-Limit` and `-Expand` parameters
  - `Get-*` function paging removes the need for fiddling with returned object limits
  - Custom object types hold relevant properties, removing the need to manually "expand" results
- `Get-WikiLabelApplied`
  - Functionality replaced with `Get-ConfluencePage -Label foo`

### Much ❤

[@lipkau](https://github.com/lipkau) refactored the entire module, and is the only reason `2.0` is a reality. In short, he is amazing. Thank you!

## [1.0].0-69 - 2016-11-28

No changelog available for version `1.0` of ConfluencePS. `1.0` was created in late 2015. Version `.69` was published to the PowerShell Gallery in Nov 2016, and it remained unchanged until `2.0`. If you're looking for things that changed prior to `2.0`...sorry, but these probably aren't the droids you're looking for. :)

[everything we closed for 2.0]: https://github.com/AtlassianPS/ConfluencePS/issues?utf8=%E2%9C%93&q=closed%3A2017-04-01..2017-08-17
[@alexsuslin]: https://github.com/alexsuslin
[@axxelG]: https://github.com/axxelG
[@beaudryj]: https://github.com/beaudryj
[@brianbunke]: https://github.com/brianbunke
[@Clijsters]: https://github.com/Clijsters
[@colhal]: https://github.com/colhal
[@Dejulia489]: https://github.com/Dejulia489
[@ebekker]: https://github.com/ebekker
[@empty03]: https://github.com/empty03
[@ehrenfeu]: https://github.com/ehrenfeu
[@FelixMelchert]: https://github.com/FelixMelchert
[@jkknorr]: https://github.com/jkknorr
[@JohnAdders]: https://github.com/JohnAdders
[@JoseAPortilloJSC]: https://github.com/JoseAPortilloJSC
[@kittholland]: https://github.com/kittholland
[@LiamLeane]: https://github.com/LiamLeane
[@lipkau]: https://github.com/lipkau
[@lukhase]: https://github.com/lukhase
[@padgers]: https://github.com/padgers
[@ritzcrackr]: https://github.com/ritzcrackr
[@ThePSAdmin]: https://github.com/ThePSAdmin
