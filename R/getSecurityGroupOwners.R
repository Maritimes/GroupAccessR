#' @title Retrieve Security Group Owners
#' @description
#' Returns the ownership relationships for managed Active Directory
#' security groups defined in the external configuration file.
#'
#' Ownership information is maintained in \code{config$group_owners}.
#' Each record associates one security group with one owner.
#'
#' Groups with multiple owners have multiple records.
#' Groups without registered owners remain in the security group
#' inventory but have no corresponding ownership records.
#'
#' This function reads configuration metadata and does not query
#' Active Directory.
#'
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with one row per group-owner relationship
#'   and columns:
#'   \describe{
#'     \item{group_name}{Name of the security group.}
#'     \item{owner}{Name of the registered group owner.}
#'   }
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getSecurityGroups}},
#'   \code{\link{validateSecurityGroups}}
#' @export
#'
#' @examples
#' \dontrun{
#' owners <- getSecurityGroupOwners()
#' head(owners)
#' }
getSecurityGroupOwners <- function(config_path = "config.R") {

  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)

  return(env$config$group_owners)
}
