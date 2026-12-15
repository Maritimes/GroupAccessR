# EXAMPLE CONFIGURATION
#
# Copy this file to a location of your choosing and rename it config.R.
# Replace the example values with those for your division.
#
# Pass the file's location to package functions using config_path.
#
# Example:
# getSecurityGroups(config_path = "C:/Users/username/Documents/config.R")
#
# Keep your actual configuration outside the package's R/ directory.
# Do not commit your division-specific configuration to a public repository.


config <- list(

  # DIVISION
  #
  # Descriptive name of your division.

  division = "Example Science Division",


  # SHAREPOINT AUTHENTICATION
  #
  # sharepoint_base_url:
  # Base URL for your organization's SharePoint sites.
  #
  # authentication_site:
  # Site identifier for a SharePoint site you can access.
  # Used by Microsoft365R to obtain an authentication token.
  # Do not enter a complete URL here.

  sharepoint_base_url = "https://yourtenant.sharepoint.com/sites/",
  authentication_site = "example-team",


  # SHAREPOINT SITES
  #
  # List the SharePoint sites whose memberships you manage.
  #
  # Format:
  # SHORT_NAME = "sharepoint-site-identifier"
  #
  # SHORT_NAME is your own convenient label.
  # The site identifier is the final portion of the site's URL.
  #
  # Add or remove entries as necessary.

  sharepoint_sites = c(
    ALL_STAFF = "example-team",
    SECTION_A = "example-section-a",
    SECTION_B = "example-section-b"
  ),


  # NETWORK FOLDER ROOTS
  #
  # Directories to scan for security-group permissions.
  #
  # IMPORTANT:
  # Backslashes must be doubled in R character strings.
  #
  # Restrict these paths to folders relevant to your division.
  # Recursive scans of large network shares can take considerable time.

  folder_roots = c(
    "\\\\server.example.ca\\Science\\ExampleDivision",
    "\\\\server.example.ca\\Shared\\ExampleDivision"
  ),


  # MAILING LISTS
  #
  # Exchange distribution lists managed by your division.
  #
  # Format:
  # SHORT_NAME = "full-email-address"
  #
  # Use the actual email address of each distribution list.
  # SHORT_NAME is used when requesting membership information.

  mailing_lists = c(
    ALL_STAFF = "example-all@example.ca",
    SECTION_A = "example-section-a@example.ca",
    SECTION_B = "example-section-b@example.ca"
  ),


  # LOCATION CLASSIFICATION RULES
  #
  # Standardize Microsoft 365 location information.
  #
  # Rules are applied to city or officeLocation values,
  # depending on the membership function.
  #
  # Format:
  # "SEARCH_PATTERN" = "STANDARD_LOCATION"
  #
  # Patterns use regular expressions.
  # The | character means OR.
  #
  # Matching is case-insensitive.
  # If multiple rules match, the last matching rule takes precedence.
  # Unmatched locations are classified as OTHER.

  location_rules = c(
    "BIO|Fish Lab|Fishlab|Strickland|Ellis|Bedford|Steenburg|Dartmouth" = "BIO",
    "Andrews|George|Penhallow|SABS" = "SABS",
    "MACTAQUAC|French Village" = "MACTAQUAC",
    "COLDBROOK" = "COLDBROOK",
    "Yarmouth" = "YARMOUTH",
    "Head Office|Main Building|City A" = "HEAD_OFFICE",
    "Field Station|City B" = "FIELD_STATION",
    "Regional Office|City C" = "REGIONAL_OFFICE"
  ),


  # INDIVIDUAL LOCATION OVERRIDES
  #
  # Optional corrections for individuals whose location
  # cannot be classified accurately using the general rules.
  #
  # Format:
  # "PARTIAL_DISPLAY_NAME" = "STANDARD_LOCATION"
  #
  # Matching is case-insensitive.
  # Overrides take precedence over general location rules.
  #
  # These examples are fictional.
  #
  # Remove all entries if overrides are unnecessary.
  # Use character() to define an empty set of overrides.

  location_overrides = c(
    "Example, Alice" = "BIO",
    "Sample, Robert" = "SABS"
  ),


  # SECURITY GROUP INVENTORY
  #
  # List the Active Directory security groups managed by your division.
  #
  # Each group must appear exactly once.
  #
  # group_name:
  # Exact Active Directory security-group name.
  #
  # purpose:
  # Optional description of the group's purpose.
  # Use NA_character_ if unknown.
  #
  # Do not include distribution lists here.
  # Those belong in mailing_lists.
  #
  # Groups without documented purposes must still be included.

  security_groups = rbind(
    data.frame(group_name = character(), purpose = character()),
    data.frame(group_name = "SCI EXAMPLE", purpose = "Division-wide access"),
    data.frame(group_name = "SCI EXAMPLE SECTION A", purpose = "Section A shared resources"),
    data.frame(group_name = "SCI EXAMPLE SECTION B", purpose = NA_character_)
  ),


  # SECURITY GROUP OWNERS
  #
  # Identify the people responsible for managing each security group.
  #
  # Format:
  # One row per group-owner relationship.
  #
  # Groups with multiple owners should have multiple records.
  #
  # group_name:
  # Must match a name in security_groups exactly.
  #
  # owner:
  # Name of the person responsible for the group.
  #
  # Groups without known owners should remain in security_groups,
  # but do not need a corresponding record here.
  #
  # These examples are fictional.

  group_owners = rbind(
    data.frame(group_name = character(), owner = character()),
    data.frame(group_name = "SCI EXAMPLE", owner = "Example, Alice"),
    data.frame(group_name = "SCI EXAMPLE", owner = "Sample, Robert"),
    data.frame(group_name = "SCI EXAMPLE SECTION A", owner = "Example, Alice")
  )

)
