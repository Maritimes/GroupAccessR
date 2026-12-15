#' @title Find Disabled Accounts in Security Groups
#' @description
#' Identifies security group members whose Active Directory distinguished
#' names contain a specified organisational unit.
#'
#' By default, searches for OU=Disabled_Accounts across all configured
#' security groups.
#'
#' @param members Optional data frame returned by getSecurityGroupMembers().
#'   If NULL, retrieves all configured security group memberships.
#' @param ou Character string identifying the organisational unit.
#'   Defaults to "OU=Disabled_Accounts".
#' @param config_path Path to the configuration file.
#' @return A data frame containing matching membership records.
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso \code{\link{getSecurityGroupMembers}}
#' @export

findDisabledAccounts <- function(
    members = NULL,
    ou = "OU=Disabled_Accounts",
    config_path = "config.R") {

  if (is.null(members)) {
    members <- getSecurityGroupMembers(
      group = "ALL",
      config_path = config_path
    )
  }

  required <- c("group_name", "member_dn", "member_type", "member_name")

  if (!all(required %in% names(members))) {
    stop("members must contain: ", paste(required, collapse = ", "))
  }

  if (!is.character(ou) || length(ou) != 1L ||
      is.na(ou) || !nzchar(ou)) {
    stop("ou must be a non-empty character string")
  }

  matches <- !is.na(members$member_dn) &
    grepl(ou, members$member_dn, fixed = FALSE, ignore.case = TRUE)

  out <- members[matches, , drop = FALSE]

  out[order(out$member_name, out$group_name), , drop = FALSE]
}
