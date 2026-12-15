#' @title Retrieve Security Group Members
#' @description
#' Retrieves direct members of one or more Active Directory security groups
#' using PowerShell and System.DirectoryServices.
#'
#' When no group is specified, all security groups defined in the
#' configuration file are queried. The function also supports
#' \code{group = "ALL"}.
#'
#' Member information includes display names, email addresses, distinguished
#' names, account types, office locations and cities.
#'
#' Office locations are standardized using the location rules and individual
#' overrides defined in the external configuration file.
#'
#' Progress messages identify the security group currently being queried.
#'
#' @param group Character vector of security group names.
#'   Defaults to \code{NULL}, which retrieves all configured groups.
#'   \code{"ALL"} also retrieves all configured groups.
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with one row per direct group member and columns:
#'   \describe{
#'     \item{group_name}{Name of the security group.}
#'     \item{member_email}{Member's email address, converted to lowercase.}
#'     \item{member_dn}{Active Directory distinguished name.}
#'     \item{member_type}{Member classification: User, Group, or Unknown.}
#'     \item{member_name}{Display name or directory object name.}
#'     \item{member_office}{Office location retrieved from Active Directory.}
#'     \item{member_city}{City retrieved from Active Directory.}
#'     \item{LOCATION}{Standardized location determined using
#'       \code{config$location_rules} and \code{config$location_overrides}.
#'       Defaults to OTHER when no classification matches.}
#'   }
#'
#' @details
#' The function retrieves direct memberships only. Nested security groups
#' are identified but their memberships are not recursively expanded.
#'
#' Location classification uses the office location when available,
#' otherwise the city. Individual overrides take precedence over general
#' location rules.
#'
#' Membership information is retrieved without modifying Active Directory.
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getSecurityGroups}},
#'   \code{\link{findUsersByLocation}}
#' @export
#'
#' @examples
#' \dontrun{
#' members <- getSecurityGroupMembers(group = "SCI EXAMPLE")
#' all_members <- getSecurityGroupMembers(group = "ALL")
#' head(members)
#' }
getSecurityGroupMembers <- function(group = NULL, config_path = "config.R") {

  if (is.null(group) || identical(group, "ALL")) {
    groups <- getSecurityGroups(config_path)
    group <- groups$group_name
  }

  if (!is.character(group) || !length(group) ||
      anyNA(group) || any(!nzchar(group))) {
    stop("group must contain valid security group names")
  }

  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)
  config <- env$config

  empty <- data.frame(
    group_name = character(),
    member_email = character(),
    member_dn = character(),
    member_type = character(),
    member_name = character(),
    member_office = character(),
    member_city = character(),
    LOCATION = character()
  )

  ps_quote <- function(x) {
    paste0("'", gsub("'", "''", x, fixed = TRUE), "'")
  }

  f <- tempfile(fileext = ".ps1")
  csv_file <- tempfile(fileext = ".csv")
  progress_file <- tempfile(fileext = ".txt")
  status_file <- tempfile(fileext = ".txt")
  error_file <- tempfile(fileext = ".txt")

  on.exit(
    unlink(c(f, csv_file, progress_file, status_file, error_file)),
    add = TRUE
  )

  ps <- c(
    "$ErrorActionPreference = 'Stop'",
    "Add-Type -AssemblyName System.DirectoryServices",
    sprintf("$progressFile = %s", ps_quote(progress_file)),
    sprintf("$csvFile = %s", ps_quote(csv_file)),
    sprintf("$statusFile = %s", ps_quote(status_file)),
    sprintf("$errorFile = %s", ps_quote(error_file)),
    "$groups = @(",
    paste(ps_quote(group), collapse = ","),
    ")",
    "try {",
    "  $results = foreach ($groupName in $groups) {",
    "    Set-Content -LiteralPath $progressFile -Value $groupName -Encoding UTF8",
    "    $s = New-Object System.DirectoryServices.DirectorySearcher",
    "    $s.Filter = \"(&(objectCategory=group)(name=$groupName))\"",
    "    $s.PropertiesToLoad.Add('member') | Out-Null",
    "    $g = $s.FindOne()",
    "    if ($g) {",
    "      foreach ($dn in $g.Properties['member']) {",
    "        $memberSearcher = New-Object System.DirectoryServices.DirectorySearcher",
    "        $memberSearcher.Filter = \"(distinguishedName=$dn)\"",
    "        $memberSearcher.PropertiesToLoad.Add('displayName') | Out-Null",
    "        $memberSearcher.PropertiesToLoad.Add('mail') | Out-Null",
    "        $memberSearcher.PropertiesToLoad.Add('name') | Out-Null",
    "        $memberSearcher.PropertiesToLoad.Add('objectClass') | Out-Null",
    "        $memberSearcher.PropertiesToLoad.Add('physicalDeliveryOfficeName') | Out-Null",
    "        $memberSearcher.PropertiesToLoad.Add('l') | Out-Null",
    "        $member = $memberSearcher.FindOne()",
    "        if ($member) {",
    "          $classes = $member.Properties['objectClass']",
    "          if ($classes -contains 'group') {",
    "            $memberType = 'Group'",
    "          } elseif ($classes -contains 'user') {",
    "            $memberType = 'User'",
    "          } else {",
    "            $memberType = 'Unknown'",
    "          }",
    "          $memberName = if ($memberType -eq 'User') {",
    "            $member.Properties['displayName'][0]",
    "          } else {",
    "            $member.Properties['name'][0]",
    "          }",
    "          $memberEmail = if ($member.Properties['mail'].Count -gt 0) {",
    "            $member.Properties['mail'][0]",
    "          } else {",
    "            $null",
    "          }",
    "          $memberOffice = if ($member.Properties['physicalDeliveryOfficeName'].Count -gt 0) {",
    "            $member.Properties['physicalDeliveryOfficeName'][0]",
    "          } else {",
    "            $null",
    "          }",
    "          $memberCity = if ($member.Properties['l'].Count -gt 0) {",
    "            $member.Properties['l'][0]",
    "          } else {",
    "            $null",
    "          }",
    "          [PSCustomObject]@{",
    "            group_name = $groupName",
    "            member_email = $memberEmail",
    "            member_dn = $dn",
    "            member_type = $memberType",
    "            member_name = $memberName",
    "            member_office = $memberOffice",
    "            member_city = $memberCity",
    "          }",
    "        }",
    "      }",
    "    }",
    "  }",
    "  if ($results) {",
    "    $results | ConvertTo-Csv -NoTypeInformation |",
    "      Set-Content -LiteralPath $csvFile -Encoding UTF8",
    "  }",
    "  Set-Content -LiteralPath $statusFile -Value 'OK'",
    "} catch {",
    "  $_ | Out-String | Set-Content -LiteralPath $errorFile",
    "  Set-Content -LiteralPath $statusFile -Value 'ERROR'",
    "  exit 1",
    "}"
  )

  writeLines(ps, f)

  system2(
    "powershell",
    c("-NoProfile", "-File", shQuote(f)),
    stdout = FALSE,
    stderr = FALSE,
    wait = FALSE
  )

  last_group <- ""
  started <- Sys.time()

  repeat {

    if (file.exists(progress_file)) {

      current <- tryCatch(
        readLines(progress_file, warn = FALSE),
        error = function(e) character()
      )

      if (length(current)) {

        current <- current[1]

        if (nzchar(current) && current != last_group) {
          message("Checking security group: ", current)
          last_group <- current
        }
      }
    }

    if (file.exists(status_file)) {
      break
    }

    if (as.numeric(difftime(Sys.time(), started, units = "secs")) > 3600) {
      stop("PowerShell did not complete within the configured safety limit.")
    }

    Sys.sleep(0.25)
  }

  status <- readLines(status_file, warn = FALSE)

  if (!length(status) || status[1] != "OK") {

    details <- if (file.exists(error_file)) {
      paste(readLines(error_file, warn = FALSE), collapse = "\n")
    } else {
      "Unknown PowerShell error"
    }

    stop("PowerShell execution failed: ", details)
  }

  if (!file.exists(csv_file) || file.size(csv_file) == 0L) {
    return(empty)
  }

  out <- utils::read.csv(csv_file, fileEncoding = "UTF-8")

  out$member_email <- tolower(out$member_email)

  location <- out$member_office

  missing_office <- is.na(location) | !nzchar(trimws(location))

  location[missing_office] <- out$member_city[missing_office]

  out$LOCATION <- classifyLocation(
    location = location,
    display_name = out$member_name,
    config = config
  )

  out <- out[
    order(out$group_name, out$member_dn),
    ,
    drop = FALSE
  ]

  return(out)
}
