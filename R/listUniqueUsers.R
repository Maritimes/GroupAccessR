#' @title List Unique Users Across Configured Groups
#' @description
#' Retrieves unique users across configured Active Directory security groups,
#' Microsoft 365 distribution lists and SharePoint sites.
#'
#' Users appearing in multiple resources are returned once, primarily using
#' email addresses for deduplication.
#'
#' An optional owner filter restricts results to security groups associated
#' with a specified owner in the configuration file.
#'
#' Nested security-group memberships are not expanded.
#'
#' @param owner Optional character string. Full or partial name of a
#'   security-group owner defined in \code{config$group_owners}.
#'   Matching is case-insensitive. Defaults to \code{NULL}, which retrieves
#'   users from all configured resources.
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with one row per unique user and columns:
#'   \describe{
#'     \item{member_name}{User's display name.}
#'     \item{member_email}{User's email address, if available.}
#'     \item{security_group_count}{Number of matching security groups.}
#'     \item{mailing_list_count}{Number of mailing lists containing the user.
#'       NA when filtering by owner.}
#'     \item{sharepoint_site_count}{Number of SharePoint sites containing
#'       the user. NA when filtering by owner.}
#'   }
#'
#' @details
#' When \code{owner} is supplied, only security groups associated with
#' the matching owner are queried.
#'
#' Mailing lists and SharePoint sites are excluded from owner-filtered
#' searches because ownership information for these resources is not
#' currently maintained in the configuration.
#'
#' Ownership is based on documented configuration records and does not
#' independently verify administrative permissions.
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getSecurityGroupMembers}},
#'   \code{\link{getSecurityGroupOwners}},
#'   \code{\link{getMailingListMembers}},
#'   \code{\link{getSharepointSiteMembers}}
#' @export
#'
#' @examples
#' \dontrun{
#' users <- listUniqueUsers()
#'
#' owned_users <- listUniqueUsers(owner = "McMahon")
#'
#' head(users)
#' }

listUniqueUsers <- function(owner = NULL, config_path = "config.R") {

  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)
  config <- env$config

  if (!is.null(owner)) {

    if (!is.character(owner) || length(owner) != 1L ||
        is.na(owner) || !nzchar(trimws(owner))) {
      stop("owner must be NULL or a non-empty character string")
    }

    owners <- getSecurityGroupOwners(config_path)

    matches <- grepl(
      tolower(trimws(owner)),
      tolower(owners$owner),
      fixed = TRUE
    )

    groups <- unique(owners$group_name[!is.na(matches) & matches])

    if (!length(groups)) {
      stop("No security groups found for owner: ", owner)
    }

  } else {

    groups <- "ALL"
  }

  security <- getSecurityGroupMembers(
    group = groups,
    config_path = config_path
  )

  security <- security[
    !is.na(security$member_type) &
      tolower(security$member_type) == "user",
    ,
    drop = FALSE
  ]

  members <- data.frame(
    member_name = security$member_name,
    member_email = security$member_email,
    resource = security$group_name,
    source = rep("Security Group", nrow(security))
  )

  if (is.null(owner)) {

    mailing <- getMailingListMembers(
      group = "ALL",
      config_path = config_path
    )

    members <- rbind(
      members,
      data.frame(
        member_name = mailing$DISPLAYNAME,
        member_email = mailing$EMAIL,
        resource = mailing$SECTION,
        source = rep("Mailing List", nrow(mailing))
      )
    )

    for (site in names(config$sharepoint_sites)) {

      sharepoint <- getSharepointSiteMembers(
        site = site,
        config_path = config_path
      )

      members <- rbind(
        members,
        data.frame(
          member_name = sharepoint$DISPLAYNAME,
          member_email = sharepoint$EMAIL,
          resource = rep(site, nrow(sharepoint)),
          source = rep("SharePoint", nrow(sharepoint))
        )
      )
    }
  }

  empty <- data.frame(
    member_name = character(),
    member_email = character(),
    security_group_count = integer(),
    mailing_list_count = integer(),
    sharepoint_site_count = integer()
  )

  if (!nrow(members)) {
    return(empty)
  }

  members$member_email <- tolower(trimws(members$member_email))

  has_email <- !is.na(members$member_email) &
    nzchar(members$member_email)

  members$key <- members$member_email

  members$key[!has_email] <- paste0(
    "name:",
    tolower(trimws(members$member_name[!has_email]))
  )

  keys <- unique(members$key)

  result <- do.call(
    rbind,
    lapply(keys, function(key) {

      x <- members[members$key == key, , drop = FALSE]

      data.frame(
        member_name = x$member_name[1],
        member_email = x$member_email[1],
        security_group_count = length(unique(
          x$resource[x$source == "Security Group"]
        )),
        mailing_list_count = if (is.null(owner)) {
          length(unique(x$resource[x$source == "Mailing List"]))
        } else {
          NA_integer_
        },
        sharepoint_site_count = if (is.null(owner)) {
          length(unique(x$resource[x$source == "SharePoint"]))
        } else {
          NA_integer_
        }
      )
    })
  )

  result <- result[
    order(result$member_name),
    ,
    drop = FALSE
  ]

  rownames(result) <- NULL

  return(result)
}
