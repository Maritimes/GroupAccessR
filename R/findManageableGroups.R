#' @title Find Security Groups with Direct Membership-Management Permissions
#' @description
#' Examines Active Directory access control lists to identify configured
#' security groups that grant a specified user direct permission to
#' modify group membership.
#'
#' Searches only groups defined in config$security_groups.
#'
#' @param user Character string. Active Directory account name, such as
#'   "McMahonM" or "ENT\\McMahonM".
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to "config.R".
#'
#' @return A data frame with columns:
#'   \describe{
#'     \item{group_name}{Security group name.}
#'     \item{identity}{Account receiving the permission.}
#'     \item{rights}{Active Directory permissions granted.}
#'     \item{permission_type}{Allow or Deny.}
#'     \item{inherited}{Whether the permission is inherited.}
#'   }
#'
#' @details
#' Identifies explicit Allow permissions for WriteProperty on the
#' Active Directory member attribute.
#'
#' Does not evaluate permissions granted through other security groups,
#' inherited permissions, broader administrative rights, or effective
#' permissions after Deny entries.
#'
#' Results indicate potential membership-management rights, not
#' guaranteed authorization to modify a group.
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getSecurityGroups}},
#'   \code{\link{getSecurityGroupOwners}}
#' @export
#'
#' @examples
#' \dontrun{
#' groups <- findManageableGroups(
#'   user = "McMahonM",
#'   config_path = "config.R"
#' )
#' }

findManageableGroups <- function(user, config_path = "config.R") {

  if (!is.character(user) || length(user) != 1L ||
      is.na(user) || !nzchar(trimws(user))) {
    stop("user must be a non-empty character string")
  }

  if (!grepl("\\", user, fixed = TRUE)) {
    user <- paste0("ENT\\", user)
  }

  groups <- getSecurityGroups(config_path)$group_name

  empty <- data.frame(
    group_name = character(),
    identity = character(),
    rights = character(),
    permission_type = character(),
    inherited = logical()
  )

  if (!length(groups)) {
    return(empty)
  }

  ps_quote <- function(x) {
    paste0("'", gsub("'", "''", x, fixed = TRUE), "'")
  }

  ps_file <- tempfile(fileext = ".ps1")
  csv_file <- tempfile(fileext = ".csv")

  on.exit(unlink(c(ps_file, csv_file)), add = TRUE)

  ps <- c(
    "$ErrorActionPreference = 'Stop'",
    "Add-Type -AssemblyName System.DirectoryServices",
    sprintf("$identity = %s", ps_quote(user)),
    sprintf("$csvFile = %s", ps_quote(csv_file)),
    "$memberGuid = [Guid]'bf9679c0-0de6-11d0-a285-00aa003049e2'",
    "$writeProperty = [System.DirectoryServices.ActiveDirectoryRights]::WriteProperty",
    "$groups = @(",
    paste(ps_quote(groups), collapse = ","),
    ")",
    "$results = foreach ($groupName in $groups) {",
    "  Write-Progress -Activity 'Checking group permissions' -Status $groupName",
    "  $s = New-Object System.DirectoryServices.DirectorySearcher",
    "  $s.Filter = \"(&(objectCategory=group)(name=$groupName))\"",
    "  $g = $s.FindOne()",
    "  if (-not $g) {",
    "    Write-Warning \"Group not found: $groupName\"",
    "    continue",
    "  }",
    "  $entry = $g.GetDirectoryEntry()",
    "  try {",
    "    foreach ($rule in $entry.ObjectSecurity.Access) {",
    "      if ($rule.IdentityReference.Value -ine $identity) { continue }",
    "      if ($rule.AccessControlType -ne 'Allow') { continue }",
    "      if ($rule.IsInherited) { continue }",
    "      if (($rule.ActiveDirectoryRights -band $writeProperty) -eq 0) { continue }",
    "      if ($rule.ObjectType -ne $memberGuid) { continue }",
    "      [PSCustomObject]@{",
    "        group_name = $groupName",
    "        identity = $rule.IdentityReference.Value",
    "        rights = $rule.ActiveDirectoryRights.ToString()",
    "        permission_type = $rule.AccessControlType.ToString()",
    "        inherited = $rule.IsInherited",
    "      }",
    "    }",
    "  } finally {",
    "    $entry.Dispose()",
    "  }",
    "}",
    "if ($results) {",
    "  $results | Export-Csv -LiteralPath $csvFile -NoTypeInformation -Encoding UTF8",
    "}"
  )

  writeLines(ps, ps_file)

  output <- suppressWarnings(
    system2(
      "powershell",
      c("-NoProfile", "-File", shQuote(ps_file)),
      stdout = TRUE,
      stderr = TRUE
    )
  )

  status <- attr(output, "status")

  if (!is.null(status) && status != 0L) {
    stop(
      "PowerShell failed:\n",
      paste(output, collapse = "\n")
    )
  }

  if (!file.exists(csv_file) || file.size(csv_file) == 0L) {
    return(empty)
  }

  out <- utils::read.csv(
    csv_file,
    fileEncoding = "UTF-8-BOM"
  )

  out$inherited <- as.logical(out$inherited)

  out <- out[
    order(out$group_name),
    ,
    drop = FALSE
  ]

  rownames(out) <- NULL

  return(out)
}
