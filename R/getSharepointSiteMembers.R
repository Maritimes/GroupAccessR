#' @title Retrieve SharePoint Site Members
#' @description
#' Retrieves members of the Microsoft 365 Group associated with a specified
#' SharePoint Online site, including group owners.
#'
#' SharePoint site identifiers and the base URL are defined in an external
#' configuration file. Authentication is handled through Microsoft365R.
#'
#' Member locations are classified using predefined geographic rules.
#'
#' @param site Character string. Name of the SharePoint site as defined in
#'   \code{config$sharepoint_sites}. Defaults to \code{"HOME"}.
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with one row per site member and columns:
#'   \describe{
#'     \item{DISPLAYNAME}{Member's display name.}
#'     \item{EMAIL}{Member's email address, converted to lowercase.}
#'     \item{LOCATION}{Classified location: BIO, SABS, MACTAQUAC,
#'       COLDBROOK, YARMOUTH, or OTHER.}
#'     \item{ACCOUNTENABLED}{Account-enabled status returned by Microsoft 365,
#'       represented as character data.}
#'   }
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso \code{\link{getMailingListMembers}}
#' @export
#'
#' @examples
#' \dontrun{
#' members <- getSharepointSiteMembers()
#' isar_members <- getSharepointSiteMembers(site = "ISAR")
#' head(members)
#' }
getSharepointSiteMembers <- function(site = "HOME", config_path = "config.R"){
  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)
  config <- env$config

  site <- match.arg(site, choices = names(config$sharepoint_sites))
  message("Checking SharePoint site: ", site)
  site <- suppressMessages(
    Microsoft365R::get_sharepoint_site(
      site_url = paste0(
        config$sharepoint_base_url,
        config$sharepoint_sites[[site]]
      )
    )
  )

  group <- site$get_group()
  members <- group$list_members()

  wanted <- c("displayName", "mail", "city", "officeLocation", "streetAddress", "accountEnabled")
  member_df <- dplyr::bind_rows(lapply(members, function(x) {
    props <- jsonlite::fromJSON(jsonlite::toJSON(x$properties, auto_unbox = TRUE), flatten = TRUE)
    props <- props[names(props) %in% wanted]
    props <- lapply(props, function(z) {
      if (length(z) == 0) NA
      else paste(unlist(z), collapse = "; ")
    })
    as.data.frame(props, stringsAsFactors = FALSE)
  }))

  member_df$LOCATION <- classifyLocation(
    location = member_df$city,
    display_name = member_df$displayName,
    config = config
  )

  member_df <- member_df |>
    dplyr::rename(ACCOUNTENABLED = accountEnabled,
                  DISPLAYNAME = displayName,
                  EMAIL=mail) |>
    dplyr::mutate(EMAIL = tolower(EMAIL)) |>
    dplyr::select(DISPLAYNAME, EMAIL, LOCATION,ACCOUNTENABLED)

  return(member_df)
}
