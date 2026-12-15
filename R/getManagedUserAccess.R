#' @title Retrieve User Memberships Across Access Systems
#' @description
#' Identifies a user's memberships across configured Active Directory
#' security groups, mailing lists and SharePoint sites.
#'
#' Supports case-insensitive partial matching against display names
#' and email addresses. Multiple users may match the same search term.
#'
#' Membership information is retrieved automatically from all three
#' systems using the configured resources.
#'
#' @param user Character string. Full or partial display name or email address.
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with one row per matching membership and columns:
#'   \describe{
#'     \item{source}{Membership source: Security Group, Mailing List, or SharePoint.}
#'     \item{resource}{Name of the group, mailing list, or SharePoint site.}
#'     \item{member_name}{Display name of the matching member.}
#'     \item{email}{Email address of the matching member, if available.}
#'   }
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getSecurityGroupMembers}},
#'   \code{\link{getMailingListMembers}},
#'   \code{\link{getSharepointSiteMembers}}
#' @export
#'
#' @examples
#' \dontrun{
#' getManagedUserAccess(user = "McMahon")
#' getManagedUserAccess(user = "Mike.McMahon@dfo-mpo.gc.ca")
#' }

getManagedUserAccess <- function(user, config_path = "config.R") {

  if (!is.character(user) || length(user) != 1L ||
      is.na(user) || !nzchar(trimws(user))) {
    stop("user must be a non-empty character string")
  }

  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)
  config <- env$config

  security_members <- getSecurityGroupMembers(group = "ALL", config_path = config_path)

  mailing_members <- getMailingListMembers(group = "ALL", config_path = config_path)

  sharepoint_members <- lapply(
    names(config$sharepoint_sites),
    function(site) {
      getSharepointSiteMembers(site = site, config_path = config_path)
    }
  )

  names(sharepoint_members) <- names(config$sharepoint_sites)

  matches <- function(names, emails) {

    query <- tolower(trimws(user))

    name_match <- !is.na(names) & grepl(query, tolower(names), fixed = TRUE)

    email_match <- !is.na(emails) & grepl(query, tolower(emails), fixed = TRUE)

    name_match | email_match
  }

  empty <- data.frame(source = character(), resource = character(), member_name = character(), email = character())

  out <- list()

  if (nrow(security_members) > 0L) {

    x <- security_members[matches(security_members$member_name, security_members$member_email), , drop = FALSE]

    if (nrow(x) > 0L) {
      out[[length(out) + 1L]] <- data.frame(source = "Security Group", resource = x$group_name, member_name = x$member_name, email = x$member_email)
    }
  }

  if (nrow(mailing_members) > 0L) {

    x <- mailing_members[matches(mailing_members$DISPLAYNAME, mailing_members$EMAIL), , drop = FALSE]

    if (nrow(x) > 0L) {
      out[[length(out) + 1L]] <- data.frame(source = "Mailing List", resource = x$SECTION, member_name = x$DISPLAYNAME, email = x$EMAIL)
    }
  }

  for (site in names(sharepoint_members)) {

    members <- sharepoint_members[[site]]

    if (nrow(members) == 0L) next

    x <- members[matches(members$DISPLAYNAME, members$EMAIL), , drop = FALSE]

    if (nrow(x) > 0L) {
      out[[length(out) + 1L]] <- data.frame(source = "SharePoint", resource = site, member_name = x$DISPLAYNAME, email = x$EMAIL)
    }
  }

  if (!length(out)) return(empty)

  result <- do.call(rbind, out)

  result <- unique(result)

  result[order(result$source, result$resource), , drop = FALSE]
}
