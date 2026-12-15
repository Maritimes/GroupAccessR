# GroupAccessR

### An R package for exploring, documenting and auditing group memberships and access permissions

**GroupAccessR** helps administrators understand and document who belongs to organizational groups and which resources those groups may provide access to.

Developed for use in a Microsoft 365 and Active Directory environment, GroupAccessR is designed to be configurable for different divisions, teams and organizational units.

Rather than maintaining separate spreadsheets of memberships and permissions, GroupAccessR retrieves information directly from Active Directory, Microsoft Graph, SharePoint and network folder access control lists.

The package supports both routine membership reviews and the discovery of groups that administrators may not have previously documented.

**GroupAccessR is read-only.** It retrieves and analyzes information but does not add or remove users, change permissions or modify Active Directory.

## What can GroupAccessR do?

GroupAccessR supports four main types of access information:

| Resource | Information retrieved |
|---|---|
| Active Directory security groups | Group memberships, including names, email addresses, distinguished names and locations |
| Microsoft 365 distribution lists | Mailing-list memberships, email addresses and standardized locations |
| SharePoint / Microsoft Teams | Memberships of Microsoft 365 Groups associated with SharePoint sites |
| Network folders | Security groups appearing in folder access control lists (ACLs) |

The package also provides tools for auditing and investigating access.

Administrators can:

- Retrieve membership information for configured security groups, mailing lists and SharePoint sites.
- Search memberships using full or partial names and email addresses.
- Discover Active Directory and Microsoft Entra ID groups beyond those explicitly configured.
- Identify direct and nested group memberships.
- Discover Microsoft 365 Groups associated with Microsoft Teams.
- Identify disabled accounts remaining in security groups.
- Generate consolidated lists of unique users across security groups and mailing lists.
- Find users associated with particular office locations.
- Determine which folders have permissions assigned to particular security groups.
- Identify which configured security groups appear in a folder's permissions.
- Document security-group ownership and purpose.
- Validate consistency between group inventories and ownership records.

GroupAccessR distinguishes between **resources explicitly configured for monitoring** and **additional groups discovered through directory searches**.

Discovering a group does not imply that the user has permission to manage it.

## Requirements

GroupAccessR is intended for users working in an environment with:

- R 4.1.0 or later.
- Windows with access to the organization's Active Directory.
- Windows PowerShell.
- Microsoft 365 and SharePoint Online access.
- Appropriate permissions to query the resources being audited.

Some functions use the following R packages:

- `Microsoft365R`
- `httr`
- `jsonlite`
- `dplyr`

Microsoft 365 authentication is handled through `Microsoft365R`.

Active Directory and network folder-permission queries use PowerShell.

> **Note:** Access to a SharePoint site does not necessarily grant permission to query every Microsoft 365 resource. Your organization's security policies and your account permissions determine what information is available.

## Installation

GroupAccessR is distributed through GitHub.

Install the package using:

```r
remotes::install_github("Maritimes/GroupAccessR")
```

Load the package:

```r
library(GroupAccessR)
```


## Getting started

### 1. Create your configuration file

GroupAccessR uses an external configuration file to identify the resources managed or monitored by your division.

A template is included in the source repository:

`inst/examples/config_example.R`

Copy this template to a location of your choosing and rename it:

`config.R`

For example:

`C:/Users/username/Documents/config.R`

Edit the file to reflect your division's resources.

For an installed package, the example can also be located using:

```r
system.file(
  "examples",
  "config_example.R",
  package = "GroupAccessR"
)
```

### 2. Configure your resources

The configuration file contains the following settings:

| Setting | Purpose |
|---|---|
| `sharepoint_base_url` | Base URL for SharePoint Online |
| `authentication_site` | SharePoint site used for authentication |
| `sharepoint_sites` | SharePoint sites whose memberships will be queried |
| `folder_roots` | Network directories to scan for permissions |
| `mailing_lists` | Distribution-list email addresses |
| `security_groups` | Managed Active Directory security groups and their purposes |
| `group_owners` | Documented security-group ownership |
| `location_rules` | Rules for standardizing office locations |
| `location_overrides` | Optional corrections to location classifications |

You can configure as many or as few resources as are relevant to your division.

The package does not require you to document the purpose or owner of every security group.

**Important:** Maintain your actual configuration file outside the installed package.

Avoid publishing internal network paths, group inventories, employee information or authentication credentials in public GitHub repositories.

### 3. Specify your configuration

Most GroupAccessR functions accept a `config_path` argument.

For example:

```r
getSecurityGroups(
  config_path = "C:/Users/username/Documents/config.R"
)
```

If `config_path` is omitted, functions using the default `"config.R"` look for that file relative to the current working directory.

## Working with security groups

### List managed security groups

```r
groups <- getSecurityGroups(
  config_path = "C:/Users/username/Documents/config.R"
)
```

Returns the configured security groups and their optional purposes.

### Retrieve security-group owners

```r
owners <- getSecurityGroupOwners(
  config_path = "C:/Users/username/Documents/config.R"
)
```

Groups may have multiple owners or no documented owners.

### Validate your configuration

```r
validateSecurityGroups(
  config_path = "C:/Users/username/Documents/config.R"
)
```

Checks that every group referenced in the ownership table exists in the configured security-group inventory.

This validates configuration consistency, not whether the groups actually exist in Active Directory.

### Retrieve security-group memberships

```r
members <- getSecurityGroupMembers(
  group = "SCI EXAMPLE",
  config_path = "C:/Users/username/Documents/config.R"
)
```

Retrieve memberships for all configured security groups:

```r
members <- getSecurityGroupMembers(
  group = "ALL",
  config_path = "C:/Users/username/Documents/config.R"
)
```

Results include:

- Security-group name.
- Member display name.
- Member email address.
- Active Directory distinguished name.
- Member type.
- Office location and city.
- Standardized location classification.

The function retrieves **direct group memberships**.

Nested security groups are identified as group objects, but their members are not automatically expanded.

Progress messages identify the security group currently being queried.

## Working with mailing lists

Retrieve members of a configured distribution list:

```r
members <- getMailingListMembers(
  group = "ALL_STAFF",
  config_path = "C:/Users/username/Documents/config.R"
)
```

Retrieve members of all configured mailing lists:

```r
members <- getMailingListMembers(
  group = "ALL",
  config_path = "C:/Users/username/Documents/config.R"
)
```

Mailing-list identifiers are defined in `config$mailing_lists`.

Results include member names, email addresses and standardized locations.

Progress messages identify the mailing list currently being queried.

## Working with SharePoint

Retrieve members of a configured SharePoint site:

```r
members <- getSharepointSiteMembers(
  site = "ALL_STAFF",
  config_path = "C:/Users/username/Documents/config.R"
)
```

The function retrieves Microsoft 365 Group membership associated with the specified SharePoint site.

This generally includes people added through Microsoft Teams.

**Important:** This is not necessarily a complete inventory of everyone who can access the site's files.

Additional SharePoint permissions and sharing links may grant access independently of Microsoft 365 Group membership.

## Working with folder permissions

GroupAccessR can examine folder permissions in two directions.

### Find folders associated with a security group

```r
folders <- getFolderPermissions(
  group = "SCI EXAMPLE",
  config_path = "C:/Users/username/Documents/config.R"
)
```

The function scans the configured network folder roots and identifies matching security-group permissions.

By default, `top_level_only = TRUE` removes descendant folders beneath already matched parent folders.

To retain all matching folders:

```r
folders <- getFolderPermissions(
  group = "SCI EXAMPLE",
  top_level_only = FALSE,
  config_path = "C:/Users/username/Documents/config.R"
)
```

### Find security groups associated with a folder

```r
groups <- getFolderPermissions(
  folder = "\\\\server.example.ca\\Science\\ExampleDivision",
  config_path = "C:/Users/username/Documents/config.R"
)
```

This examines the specified folder's ACL, including inherited permission entries, and identifies matching configured security groups.

**Note:** Folder permissions do not necessarily establish effective user access.

Nested groups, deny rules and network share permissions may affect the final result.

Recursive folder scans can take considerable time, particularly on large network shares.

## Investigating individual access

GroupAccessR provides two complementary approaches to investigating a user's memberships.

### Search within configured resources

Use `getManagedUserAccess()` to identify a person's memberships within the security groups, mailing lists and SharePoint sites defined in your configuration.

```r
access <- getManagedUserAccess(
  user = "Smith",
  config_path = "C:/Users/username/Documents/config.R"
)
```

You can search using:

- Full display names.
- Partial display names.
- Email addresses.
- Partial email addresses.

For example:

```r
access <- getManagedUserAccess(
  user = "jane.smith",
  config_path = "C:/Users/username/Documents/config.R"
)
```

Results identify:

- Membership source.
- Group, mailing list or SharePoint site.
- Member name.
- Email address.

Partial searches may return multiple people.

**Best suited for:** Routine reviews of resources your division manages or monitors.

### Discover memberships beyond configured resources

Use `findUserMemberships()` to discover a person's Active Directory and Microsoft Entra ID memberships more broadly.

Unlike `getManagedUserAccess()`, this function is not restricted to the groups defined in your configuration.

```r
memberships <- findUserMemberships(
  email = "user@example.ca",
  config_path = "C:/Users/username/Documents/config.R"
)
```

The function retrieves:

- Direct Active Directory group memberships.
- Nested Active Directory group memberships.
- Direct Microsoft Entra ID group memberships.
- Transitive Microsoft Entra ID group memberships.
- Microsoft 365 Groups, including Teams-enabled groups.
- Group names, types and identifiers where available.

Results include the following fields:

| Column | Description |
|---|---|
| `group_name` | Group display name |
| `group_dn` | Active Directory distinguished name, where available |
| `group_id` | Microsoft Entra ID group identifier, where available |
| `group_type` | Security Group, Distribution Group, Microsoft 365 Group or other classification |
| `group_email` | Group email address, if available |
| `membership_type` | Direct or Nested |
| `depth` | Active Directory nesting depth, where available |
| `via_group` | Intermediate Active Directory group, where available |
| `teams_enabled` | Whether Microsoft Graph identifies the group as Teams-enabled |
| `source` | Active Directory or Microsoft Graph |

#### Direct versus nested memberships

Direct membership means the user belongs directly to the group.

Nested membership means the user belongs to the group through another group.

To examine direct memberships only:

```r
direct <- memberships[
  memberships$membership_type == "Direct",
  ,
  drop = FALSE
]
```

To examine nested memberships:

```r
nested <- memberships[
  memberships$membership_type == "Nested",
  ,
  drop = FALSE
]
```

#### Identify Teams-enabled groups

```r
teams <- memberships[
  !is.na(memberships$teams_enabled) &
    memberships$teams_enabled,
  ,
  drop = FALSE
]
```

A Teams-enabled group is a Microsoft 365 Group associated with Microsoft Teams.

The function does not independently inspect every SharePoint permission associated with that group.

#### Important considerations

- Some groups appear in both Active Directory and Microsoft Graph.
- These records are retained separately rather than automatically reconciled.
- Some groups may be managed by central IT rather than your division.
- Microsoft Graph results depend on the permissions available to the authenticated user.
- Cloud-only Microsoft 365 Groups may not appear in on-premises Active Directory.
- Directory-wide discovery does not establish whether you can modify a group's membership.

**Best suited for:** Discovering previously unknown memberships and identifying resources that may warrant further investigation.

## Reviewing unique users

### List unique users

`listUniqueUsers()` combines users from configured security groups and mailing lists into a consolidated inventory.

```r
users <- listUniqueUsers(
  config_path = "C:/Users/username/Documents/config.R"
)
```

The function:

- Retrieves users from configured security groups.
- Retrieves users from configured mailing lists.
- Removes duplicate users where possible.
- Returns member names and email addresses.
- Reports the number of security groups and mailing lists containing each user.

Users are primarily deduplicated by email address.

Where email addresses are unavailable, display names are used.

This is particularly useful for periodic membership reviews.

For example, a manager could review the resulting list and identify people who have retired, transferred or otherwise no longer require access.

**Important:** This inventory covers configured security groups and mailing lists. It does not represent every employee in the organization.

### Find disabled accounts

```r
disabled <- findDisabledAccounts(
  config_path = "C:/Users/username/Documents/config.R"
)
```

By default, this identifies security-group members whose Active Directory distinguished names contain:

`OU=Disabled_Accounts`

A different organizational unit can be specified:

```r
disabled <- findDisabledAccounts(
  ou = "OU=Former_Employees",
  config_path = "C:/Users/username/Documents/config.R"
)
```

**Important:** This searches distinguished names for a specified organizational unit.

It does not directly check Active Directory's account-enabled status.

## Understanding location information

Active Directory and Microsoft 365 profile information can contain inconsistent office-location descriptions.

GroupAccessR allows administrators to standardize these values through two configuration settings:

- `location_rules`: General location-matching patterns.
- `location_overrides`: Optional individual exceptions.

For example, several different office descriptions could be classified under one standardized location.

Location classifications are applied using the internal `classifyLocation()` helper.

The classification process:

1. Assigns `"OTHER"` by default.
2. Applies general location rules.
3. Applies individual overrides.
4. Returns the standardized location.

Individual overrides take precedence over general location rules.

Location classifications are intended for reporting convenience and depend on the quality of the underlying directory information.

### Find users by location

Use `findUsersByLocation()` to identify users associated with a standardized location.

```r
users <- findUsersByLocation(
  location = "BIO",
  config_path = "C:/Users/username/Documents/config.R"
)
```

The function searches configured:

- Active Directory security groups.
- Microsoft 365 mailing lists.
- SharePoint sites.

Matching users are combined and deduplicated, primarily by email address.

Valid location classifications are determined by the external configuration file.

The `"OTHER"` classification represents users whose location cannot be assigned using the configured rules, as well as users explicitly assigned to `"OTHER"` through an override.

**Note:** A person's location information may differ between Active Directory and Microsoft 365. The function does not independently verify their physical work location.

## Choosing the right function

| Task | Recommended function |
|---|---|
| List configured security groups | `getSecurityGroups()` |
| Retrieve documented group owners | `getSecurityGroupOwners()` |
| Validate group configuration | `validateSecurityGroups()` |
| Retrieve security-group members | `getSecurityGroupMembers()` |
| Retrieve mailing-list members | `getMailingListMembers()` |
| Retrieve SharePoint site members | `getSharepointSiteMembers()` |
| Find folders associated with security groups | `getFolderPermissions()` |
| Find security groups associated with a folder | `getFolderPermissions()` |
| Search a user's configured memberships | `getUserAccess()` |
| Discover a user's broader AD and Entra memberships | `findUserMemberships()` |
| Generate a consolidated user inventory | `listUniqueUsers()` |
| Identify disabled accounts in configured groups | `findDisabledAccounts()` |
| Find users by standardized location | `findUsersByLocation()` |

## Limitations

GroupAccessR supports access documentation and auditing. It does not replace formal identity-management or security-administration tools.

Current limitations include:

- Most retrieval functions operate on resources explicitly defined in `config.R`.
- `findUserMemberships()` can discover additional groups through Active Directory and Microsoft Graph.
- `getSecurityGroupMembers()` retrieves direct memberships but does not recursively expand nested groups.
- `findUserMemberships()` supports direct and nested membership discovery.
- Groups synchronized between Active Directory and Microsoft Entra ID may appear twice.
- Directory-wide discovery does not establish whether a group is managed by your division.
- Microsoft 365 Group membership does not capture every possible SharePoint permission.
- Direct SharePoint permissions, site-specific groups and sharing links are not comprehensively audited.
- Folder ACL entries do not necessarily establish effective user access.
- Some queries may take considerable time, particularly recursive network folder scans.
- Results reflect information available at the time of retrieval.
- Access to some resources may be restricted by organizational permissions.
- Location classifications depend on directory information and configured matching rules.

The package does not grant, revoke or otherwise modify access.

## Contributing

GroupAccessR was developed to make routine access-management tasks easier and more transparent.

Contributions, bug reports and suggestions are welcome, particularly from administrators interested in using the package across different divisions.

Please avoid including confidential organizational information, employee details, authentication credentials or internal network paths in public issues or contributions.

## Author

**Mike McMahon**

Fisheries and Oceans Canada

## Licence

GroupAccessR is intended to be distributed under the MIT Licence.

See `LICENSE.md` for details.

## Project status

GroupAccessR is under active development.

Its current capabilities include:

- Configured security-group and mailing-list membership retrieval.
- SharePoint/Microsoft 365 Group membership retrieval.
- Directory-wide Active Directory and Microsoft Entra ID membership discovery.
- Direct and nested group-membership identification.
- Microsoft Teams group identification.
- Network folder-permission inspection.
- Consolidated user inventories.
- Disabled-account identification.
- Location-based user searches.

Future development may include:

- Membership comparisons between groups.
- Historical membership snapshots and change tracking.
- Identification of undocumented or unowned groups.
- Additional access-review and reporting tools.
- Improved reconciliation of groups synchronized between Active Directory and Microsoft Entra ID.

The package is intended to support informed access reviews while leaving access-management decisions and changes to authorized administrators.
