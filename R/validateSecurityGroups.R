#' @title Validate Security Group Configuration
#' @description
#' Validates consistency between the configured security group inventory
#' and its associated ownership records.
#'
#' Checks that every group referenced in \code{config$group_owners}
#' also exists in \code{config$security_groups}.
#'
#' Security groups without registered owners or purpose descriptions
#' are considered valid.
#'
#' This function validates configuration metadata only. It does not
#' verify group existence, membership, or ownership in Active Directory.
#'
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return \code{TRUE} if all ownership records reference configured
#'   security groups. Otherwise, an error identifying unknown groups.
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getSecurityGroups}},
#'   \code{\link{getSecurityGroupOwners}}
#' @export
#'
#' @examples
#' \dontrun{
#' validateSecurityGroups()
#' }
validateSecurityGroups <- function(config_path = "config.R") {

  groups <- getSecurityGroups(config_path)
  owners <- getSecurityGroupOwners(config_path)

  missing <- setdiff(
    owners$group_name,
    groups$group_name
  )

  if (length(missing) > 0) {
    stop(
      "Unknown groups in owner table: ",
      paste(missing, collapse = ", ")
    )
  }

  return(TRUE)
}
