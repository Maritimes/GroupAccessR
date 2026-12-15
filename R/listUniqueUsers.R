#' @title Retrieve Unique Group Users
#' @description
#' Retrieves unique users across all configured Active Directory security
#' groups and Microsoft 365 distribution lists.
#'
#' Users appearing in multiple groups or mailing lists are returned once.
#' Email addresses are used to identify duplicate users across sources.
#' Nested security-group memberships are not expanded.
#'
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with columns:
#'   \describe{
#'     \item{member_name}{User's display name.}
#'     \item{member_email}{User's email address, if available.}
#'     \item{security_group_count}{Number of security groups containing the user.}
#'     \item{mailing_list_count}{Number of mailing lists containing the user.}
#'   }
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getSecurityGroupMembers}},
#'   \code{\link{getMailingListMembers}}
#' @export
#'
#' @examples
#' \dontrun{
#' users <- getGroupUsers()
#' head(users)
#' }

listUniqueUsers <- function(config_path = "config.R") {

  security <- getSecurityGroupMembers(
    group = "ALL",
    config_path = config_path
  )

  mailing <- getMailingListMembers(
    group = "ALL",
    config_path = config_path
  )

  security <- security[
    !is.na(security$member_type) &
      tolower(security$member_type) == "user",
    ,
    drop = FALSE
  ]

  security <- data.frame(
    member_name = security$member_name,
    member_email = security$member_email,
    resource = security$group_name,
    source = "Security Group"
  )

  mailing <- data.frame(
    member_name = mailing$DISPLAYNAME,
    member_email = mailing$EMAIL,
    resource = mailing$SECTION,
    source = "Mailing List"
  )

  members <- rbind(security, mailing)

  empty <- data.frame(
    member_name = character(),
    member_email = character(),
    security_group_count = integer(),
    mailing_list_count = integer()
  )

  if (nrow(members) == 0L) {
    return(empty)
  }

  members$member_email <- tolower(trimws(members$member_email))

  #assign("groupUsers_debug", members, envir = .GlobalEnv)

  members$key <- ifelse(
    !is.na(members$member_email) & nzchar(members$member_email),
    members$member_email,
    paste0("name:", tolower(trimws(members$member_name)))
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
        mailing_list_count = length(unique(
          x$resource[x$source == "Mailing List"]
        ))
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
