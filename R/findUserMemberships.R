#' @title Find User Group Memberships Across Active Directory and Microsoft 365
#' @description
#' Discovers the Active Directory and Microsoft Entra ID groups to which
#' a specified user belongs, including direct and nested memberships.
#'
#' Unlike \code{getUserAccess()}, this function searches independently
#' of the group inventory defined in the configuration file. It can
#' therefore identify previously unknown security groups, distribution
#' groups, Microsoft 365 Groups and Teams-enabled groups.
#'
#' Active Directory memberships are retrieved using PowerShell and
#' System.DirectoryServices.DirectorySearcher. Microsoft Entra ID
#' memberships are retrieved using Microsoft Graph.
#'
#' @param email Character string. Email address of the user whose
#'   memberships are to be retrieved.
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}. Used for Microsoft 365 authentication.
#'
#' @return A data frame with one row per discovered membership and columns:
#'   \describe{
#'     \item{group_name}{Display name of the group.}
#'     \item{group_dn}{Active Directory distinguished name, where available.}
#'     \item{group_id}{Microsoft Entra ID group identifier, where available.}
#'     \item{group_type}{Group classification, including Security Group,
#'       Distribution Group, Mail-enabled Security Group,
#'       Microsoft 365 Group, or Other.}
#'     \item{group_email}{Group email address, if available.}
#'     \item{membership_type}{Direct or Nested membership.}
#'     \item{depth}{Active Directory membership depth. Direct memberships
#'       have depth 1. Nested Microsoft Graph memberships have unknown depth.}
#'     \item{via_group}{Immediate child group through which an Active
#'       Directory nested membership was discovered.}
#'     \item{teams_enabled}{Logical. Whether Microsoft Graph identifies
#'       the group as Teams-enabled. May be NA for Active Directory groups.}
#'     \item{source}{Membership source: Active Directory or Microsoft  Graph.}
#'   }
#'
#' @details
#' Active Directory direct memberships are obtained from the user's
#' memberOf attribute. Nested memberships are discovered by recursively
#' examining the memberOf attributes of parent groups.
#'
#' Microsoft Graph memberships are retrieved using the memberOf and
#' transitiveMemberOf endpoints. Group identifiers are compared to
#' distinguish direct from nested memberships.
#'
#' Microsoft 365 Groups are identified using the Unified group type.
#' Teams-enabled groups are identified using the Team resource
#' provisioning option.
#'
#' Results from Active Directory and Microsoft Graph are retained
#' separately. Groups synchronized between the two systems may
#' therefore appear more than once.
#'
#' The function handles Microsoft Graph pagination.
#'
#' Results are subject to directory visibility and account permissions.
#' Primary Active Directory group membership may not be included.
#'
#' Microsoft 365 Group membership does not necessarily establish
#' effective SharePoint access. Direct site permissions, SharePoint
#' groups and file-sharing links are not examined.
#'
#' This function is read-only and does not modify memberships.
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getUserAccess}},
#'   \code{\link{getSecurityGroupMembers}},
#'   \code{\link{getSharepointSiteMembers}}
#' @export
#'
#' @examples
#' \dontrun{
#' memberships <- findUserMemberships(
#'   email = "user@example.ca"
#' )
#'
#' direct <- memberships[
#'   memberships$membership_type == "Direct",
#'   ,
#'   drop = FALSE
#' ]
#'
#' teams <- memberships[
#'   !is.na(memberships$teams_enabled) &
#'     memberships$teams_enabled,
#'   ,
#'   drop = FALSE
#' ]
#' }
#'     \}
findUserMemberships <- function(email, config_path = "config.R") {

  if (!is.character(email) || length(email) != 1L ||
      is.na(email) || !grepl("^[^@]+@[^@]+$", email)) {
    stop("email must be a valid email address")
  }

  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)
  config <- env$config

  ps_quote <- function(x) {
    paste0("'", gsub("'", "''", x, fixed = TRUE), "'")
  }

  empty <- data.frame(
    group_name = character(),
    group_dn = character(),
    group_id = character(),
    group_type = character(),
    group_email = character(),
    membership_type = character(),
    depth = integer(),
    via_group = character(),
    teams_enabled = logical(),
    source = character(),
    stringsAsFactors = FALSE
  )

  message("Checking Active Directory memberships")

  ps_file <- tempfile(fileext = ".ps1")
  csv_file <- tempfile(fileext = ".csv")

  on.exit(unlink(c(ps_file, csv_file)), add = TRUE)

  ps <- c(
    "$ErrorActionPreference = 'Stop'",
    "Add-Type -AssemblyName System.DirectoryServices",
    sprintf("$email = %s", ps_quote(email)),
    sprintf("$csvFile = %s", ps_quote(csv_file)),
    "$searcher = New-Object System.DirectoryServices.DirectorySearcher",
    "$searcher.Filter = \"(&(objectCategory=person)(objectClass=user)(mail=$email))\"",
    "$searcher.PropertiesToLoad.Add('memberOf') | Out-Null",
    "$user = $searcher.FindOne()",
    "if (-not $user) { throw \"User not found: $email\" }",
    "$queue = New-Object System.Collections.Queue",
    "$visited = @{}",
    "$results = New-Object System.Collections.Generic.List[object]",
    "foreach ($dn in $user.Properties['memberOf']) {",
    "  $queue.Enqueue([PSCustomObject]@{",
    "    DN = [string]$dn",
    "    Depth = 1",
    "    Via = $null",
    "  })",
    "}",
    "while ($queue.Count -gt 0) {",
    "  $item = $queue.Dequeue()",
    "  $key = $item.DN.ToLowerInvariant()",
    "  if ($visited.ContainsKey($key)) { continue }",
    "  $visited[$key] = $true",
    "  $s = New-Object System.DirectoryServices.DirectorySearcher",
    "  $escapedDN = $item.DN.Replace('\\', '\\5c').Replace('*', '\\2a').Replace('(', '\\28').Replace(')', '\\29')",
    "  $s.Filter = \"(&(objectCategory=group)(distinguishedName=$escapedDN))\"",
    "  $s.PropertiesToLoad.Add('name') | Out-Null",
    "  $s.PropertiesToLoad.Add('groupType') | Out-Null",
    "  $s.PropertiesToLoad.Add('mail') | Out-Null",
    "  $s.PropertiesToLoad.Add('memberOf') | Out-Null",
    "  $group = $s.FindOne()",
    "  if (-not $group) {",
    "    Write-Warning \"Group not found: $($item.DN)\"",
    "    continue",
    "  }",
    "  $name = [string]$group.Properties['name'][0]",
    "  $groupType = [int64]$group.Properties['grouptype'][0]",
    "  $type = if (($groupType -band 2147483648) -ne 0) {",
    "    'Security Group'",
    "  } else {",
    "    'Distribution Group'",
    "  }",
    "  $groupEmail = if ($group.Properties['mail'].Count -gt 0) {",
    "    [string]$group.Properties['mail'][0]",
    "  } else {",
    "    $null",
    "  }",
    "  $results.Add([PSCustomObject]@{",
    "    group_name = $name",
    "    group_dn = $item.DN",
    "    group_type = $type",
    "    group_email = $groupEmail",
    "    membership_type = if ($item.Depth -eq 1) { 'Direct' } else { 'Nested' }",
    "    depth = $item.Depth",
    "    via_group = $item.Via",
    "  })",
    "  foreach ($parent in $group.Properties['memberof']) {",
    "    $queue.Enqueue([PSCustomObject]@{",
    "      DN = [string]$parent",
    "      Depth = $item.Depth + 1",
    "      Via = $name",
    "    })",
    "  }",
    "}",
    "if ($results.Count -gt 0) {",
    "  $results | Export-Csv -LiteralPath $csvFile -NoTypeInformation -Encoding UTF8",
    "}"
  )

  writeLines(ps, ps_file)

  output <- suppressWarnings(system2(
    "powershell",
    c("-NoProfile", "-File", shQuote(ps_file)),
    stdout = TRUE,
    stderr = TRUE
  ))

  status <- attr(output, "status")

  if (!is.null(status) && status != 0L) {
    stop(paste(output, collapse = "\n"))
  }

  ad <- empty

  if (file.exists(csv_file) && file.size(csv_file) > 0L) {

    x <- utils::read.csv(
      csv_file,
      fileEncoding = "UTF-8-BOM",
      stringsAsFactors = FALSE
    )

    ad <- data.frame(
      group_name = x$group_name,
      group_dn = x$group_dn,
      group_id = NA_character_,
      group_type = x$group_type,
      group_email = x$group_email,
      membership_type = x$membership_type,
      depth = as.integer(x$depth),
      via_group = x$via_group,
      teams_enabled = NA,
      source = "Active Directory"
    )
  }

  message("Checking Microsoft Graph memberships")

  site <- Microsoft365R::get_sharepoint_site(
    site_url = paste0(
      config$sharepoint_base_url,
      config$authentication_site
    )
  )

  token <- site$token$credentials$access_token

  graph_get <- function(url) {

    records <- list()
    page <- 0L

    while (!is.null(url)) {

      page <- page + 1L

      if (page > 1000L) {
        stop("Microsoft Graph pagination exceeded safety limit")
      }

      resp <- httr::GET(
        url,
        httr::add_headers(
          Authorization = paste("Bearer", token)
        ),
        httr::accept_json()
      )

      httr::stop_for_status(resp)

      content <- httr::content(
        resp,
        as = "parsed",
        simplifyVector = FALSE
      )

      if (length(content$value)) {
        records <- c(records, content$value)
      }

      url <- content[["@odata.nextLink"]]
    }

    records
  }

  user_id <- utils::URLencode(email, reserved = TRUE)

  base_url <- paste0(
    "https://graph.microsoft.com/v1.0/users/",
    user_id
  )

  message("Retrieving direct Microsoft Graph memberships")

  direct <- graph_get(
    paste0(base_url, "/memberOf")
  )

  message("Retrieving transitive Microsoft Graph memberships")

  transitive <- graph_get(
    paste0(base_url, "/transitiveMemberOf")
  )

  direct_ids <- vapply(
    direct,
    function(x) {
      if (is.null(x$id)) NA_character_ else x$id
    },
    character(1)
  )

  get_property <- function(x, field) {

    value <- x[[field]]

    if (is.null(value) || !length(value)) {
      return(NA_character_)
    }

    as.character(value[[1]])
  }

  has_value <- function(x, field, value) {

    values <- x[[field]]

    if (is.null(values)) {
      return(FALSE)
    }

    value %in% unlist(values, use.names = FALSE)
  }

  classify_group <- function(x) {

    unified <- has_value(x, "groupTypes", "Unified")

    security <- isTRUE(x$securityEnabled)

    mail <- isTRUE(x$mailEnabled)

    if (unified) {
      return("Microsoft 365 Group")
    }

    if (security && mail) {
      return("Mail-enabled Security Group")
    }

    if (security) {
      return("Security Group")
    }

    if (mail) {
      return("Distribution Group")
    }

    "Other"
  }

  graph <- empty

  if (length(transitive)) {

    graph_rows <- lapply(transitive, function(x) {

      id <- get_property(x, "id")

      if (is.na(id)) {
        return(NULL)
      }

      direct_member <- id %in% direct_ids

      data.frame(
        group_name = get_property(x, "displayName"),
        group_dn = NA_character_,
        group_id = id,
        group_type = classify_group(x),
        group_email = get_property(x, "mail"),
        membership_type = if (direct_member) "Direct" else "Nested",
        depth = if (direct_member) 1L else NA_integer_,
        via_group = NA_character_,
        teams_enabled = has_value(
          x,
          "resourceProvisioningOptions",
          "Team"
        ),
        source = "Microsoft Graph",
        stringsAsFactors = FALSE
      )
    })

    graph_rows <- Filter(Negate(is.null), graph_rows)

    if (length(graph_rows)) {
      graph <- do.call(rbind, graph_rows)
    }
  }

  result <- rbind(ad, graph)

  if (!nrow(result)) {
    return(empty)
  }

  result$group_email <- tolower(result$group_email)

  result <- unique(result)

  result <- result[
    order(
      result$source,
      result$membership_type,
      result$group_name,
      na.last = TRUE
    ),
    ,
    drop = FALSE
  ]

  rownames(result) <- NULL

  return(result)
}
