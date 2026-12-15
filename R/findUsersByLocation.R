#' @title Find Users by Location
#' @description
#' Identifies users associated with a specified standardized location
#' across configured Active Directory security groups, Microsoft 365
#' distribution lists and SharePoint sites.
#'
#' Location classifications are obtained from the underlying membership
#' functions, using the location rules and individual overrides defined
#' in the external configuration file.
#'
#' Results are combined and deduplicated, primarily using email addresses.
#'
#' @param location Character string. Standardized location to search for,
#'   such as \code{"BIO"}, \code{"SABS"} or \code{"OTHER"}.
#'   Matching is case-insensitive.
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with one row per unique matching user and columns:
#'   \describe{
#'     \item{member_name}{User's display name.}
#'     \item{email}{User's email address, converted to lowercase.}
#'     \item{LOCATION}{Standardized location matching the requested value.}
#'     \item{source}{Membership source from which the retained record
#'       originated: Security Group, Mailing List, or SharePoint.}
#'   }
#'
#' @details
#' The function retrieves memberships from all configured security groups,
#' mailing lists and SharePoint sites.
#'
#' Users appearing in multiple sources are returned once when their email
#' addresses match. When an email address is unavailable, the display name
#' is used for deduplication.
#'
#' When duplicate records are found, the first matching record is retained.
#' The source column therefore does not necessarily identify every system
#' containing that user.
#'
#' Location information depends on the completeness and accuracy of
#' Active Directory and Microsoft 365 profile information.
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
#' users <- findUsersByLocation("BIO")
#'
#' users <- findUsersByLocation(
#'   location = "SABS",
#'   config_path = "C:/Users/username/Documents/config.R"
#' )
#' }
#' @title Find Users by Location
#' @description
#' Identifies users assigned to a specified standardized location
#' across configured security groups, mailing lists and SharePoint sites.
#'
#' Location classifications are determined by the rules and overrides
#' defined in the external configuration file.
#'
#' @param location Character string. Standardized location to search for.
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame containing member_name, email, LOCATION and source.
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
#' users <- findUsersByLocation("BIO")
#' }

findUsersByLocation <- function(location, config_path = "config.R") {

  if (!is.character(location) || length(location) != 1L ||
      is.na(location) || !nzchar(trimws(location))) {
    stop("location must be a non-empty character string")
  }

  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)
  config <- env$config

  security <- getSecurityGroupMembers(
    group = "ALL",
    config_path = config_path
  )

  mailing <- getMailingListMembers(
    group = "ALL",
    config_path = config_path
  )

  sharepoint <- lapply(
    names(config$sharepoint_sites),
    function(site) {
      getSharepointSiteMembers(
        site = site,
        config_path = config_path
      )
    }
  )

  security <- security[
    !is.na(security$member_type) &
      tolower(security$member_type) == "user",
    ,
    drop = FALSE
  ]

  result <- data.frame(
    member_name = security$member_name,
    email = security$member_email,
    LOCATION = security$LOCATION,
    source = "Security Group"
  )

  result <- rbind(
    result,
    data.frame(
      member_name = mailing$DISPLAYNAME,
      email = mailing$EMAIL,
      LOCATION = mailing$LOCATION,
      source = "Mailing List"
    )
  )

  for (site in sharepoint) {
    result <- rbind(
      result,
      data.frame(
        member_name = site$DISPLAYNAME,
        email = site$EMAIL,
        LOCATION = site$LOCATION,
        source = "SharePoint"
      )
    )
  }

  result <- result[
    !is.na(result$LOCATION) &
      toupper(result$LOCATION) == toupper(trimws(location)),
    ,
    drop = FALSE
  ]

  result$email <- tolower(result$email)

  result <- unique(result)

  result <- result[
    order(result$member_name, result$source),
    ,
    drop = FALSE
  ]

  key <- ifelse(
    !is.na(result$email) & nzchar(result$email),
    result$email,
    paste0("name:", result$member_name)
  )

  result <- result[!duplicated(key), , drop = FALSE]

  rownames(result) <- NULL

  return(result)
}
