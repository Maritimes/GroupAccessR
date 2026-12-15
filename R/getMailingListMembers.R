#' @title Retrieve Mailing List Members
#' @description
#' Retrieves members of one or more Microsoft 365 distribution lists using
#' the Microsoft Graph API.
#'
#' Mailing-list names and email addresses are defined in an external
#' configuration file. Authentication uses a SharePoint site access token
#' obtained through Microsoft365R.
#'
#' Supports retrieving a single mailing list or all configured lists.
#' Nested mailing-list addresses are excluded from the results.
#'
#' Member locations are classified using predefined geographic rules
#' and individual overrides.
#'
#' @param group Character string. Mailing-list short name as defined in
#'   \code{config$mailing_lists}, or \code{"ALL"} to retrieve every
#'   configured mailing list. Defaults to \code{"ALL"}.
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with one row per mailing-list member and columns:
#'   \describe{
#'     \item{DISPLAYNAME}{Member's display name.}
#'     \item{EMAIL}{Member's email address, converted to lowercase.}
#'     \item{SECTION}{Short name of the mailing list.}
#'     \item{LOCATION}{Classified location: BIO, SABS, MACTAQUAC,
#'       COLDBROOK, YARMOUTH, or OTHER.}
#'     \item{MAILLIST}{Email address of the distribution list.}
#'   }
#'
#' When \code{group = "ALL"}, results from all configured lists are
#' concatenated. Members belonging to multiple lists appear once per list.
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso \code{\link{getSharepointSiteMembers}}
#' @export
#'
#' @examples
#' \dontrun{
#' all_members <- getMailingListMembers()
#' isar_members <- getMailingListMembers(group = "ISAR")
#' head(all_members)
#' }
getMailingListMembers <- function(group = "ALL", config_path = "config.R") {
  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)
  config <- env$config

  email_map <- as.list(config$mailing_lists)
  group_emails <- tolower(unlist(email_map))

  choices <- c(names(email_map), "ALL")
  group <- match.arg(group, choices = choices)

  groups_to_fetch <- if (group == "ALL") names(email_map) else group

  site_url <- paste0(
    config$sharepoint_base_url,
    config$authentication_site
  )

  site <- suppressMessages(
    Microsoft365R::get_sharepoint_site(site_url = site_url)
  )

  token <- site$token$credentials$access_token

  fetch_group <- function(group_name) {
    message("Checking mailing list: ", group_name)
    group_email <- email_map[[group_name]]

    resp <- httr::GET(
      "https://graph.microsoft.com/v1.0/groups",
      httr::add_headers(Authorization = paste("Bearer", token)),
      httr::accept_json(),
      query = list(`$filter` = paste0("mail eq '", group_email, "'"))
    )
    httr::stop_for_status(resp)
    group_id <- httr::content(resp, as = "parsed", simplifyVector = TRUE)$value$id
    resp2 <- httr::GET(
      sprintf("https://graph.microsoft.com/v1.0/groups/%s/members?$select=displayName,mail,officeLocation", group_id), #
      httr::add_headers(Authorization = paste("Bearer", token)),
      httr::accept_json()
    )
    httr::stop_for_status(resp2)
    result <- httr::content(resp2, as = "parsed", simplifyVector = TRUE)$value
    result$`@odata.type` <- NULL
    result$LOCATION <- NA
    result$SECTION <- group_name
    result$MAILLIST <- group_email
    result$EMAIL <- tolower(result$mail)
    result <- result[!tolower(result$EMAIL) %in% group_emails, ,drop=FALSE]

    result$LOCATION <- classifyLocation(
      location = result$officeLocation,
      display_name = result$displayName,
      config = config
    )

    return(result)
  }
  res <- dplyr::bind_rows(lapply(groups_to_fetch, fetch_group)) |> dplyr::arrange(displayName)
  res <- res |> dplyr::rename(DISPLAYNAME = displayName) |>
    dplyr::select(DISPLAYNAME, EMAIL, SECTION, LOCATION, MAILLIST)
  return(res)
}
