#' @title Retrieve Configured Security Groups
#' @description
#' Returns the inventory of managed Active Directory security groups
#' defined in the external configuration file.
#'
#' Group names and optional purpose descriptions are maintained in
#' \code{config$security_groups}.
#'
#' All configured groups are returned, including those without
#' purpose descriptions or registered owners.
#'
#' This function reads configuration metadata and does not query
#' Active Directory.
#'
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with one row per configured security group
#'   and columns:
#'   \describe{
#'     \item{group_name}{Name of the security group.}
#'     \item{purpose}{Optional description of the group's purpose.
#'       May be \code{NA}.}
#'   }
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getSecurityGroupOwners}},
#'   \code{\link{validateSecurityGroups}}
#' @export
#'
#' @examples
#' \dontrun{
#' groups <- getSecurityGroups()
#' head(groups)
#' }
getSecurityGroups <- function(config_path = "config.R") {

  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)

  return(env$config$security_groups)
}
