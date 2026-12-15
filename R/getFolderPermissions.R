#' @title Retrieve Folder Permissions for Security Groups
#' @description
#' Examines Windows folder access control lists (ACLs) to identify
#' permissions associated with configured Active Directory security groups.
#'
#' Supports two query modes:
#' \itemize{
#'   \item Group-based: Given one or more security groups, recursively
#'     identifies folders where those groups appear in the ACL.
#'   \item Folder-based: Given a folder path, identifies configured
#'     security groups appearing in that folder's ACL, including
#'     inherited permission entries.
#' }
#'
#' Group-based searches use the network roots defined in
#' \code{config$folder_roots}. Folder-based searches examine only
#' the specified folder.
#'
#' Queries are performed using PowerShell and Get-Acl.
#'
#' @param group Character vector of security group names.
#'   Defaults to \code{NULL}, which searches all configured groups
#'   when \code{folder} is also \code{NULL}.
#' @param folder Character string. Full path to a folder whose ACL
#'   should be examined. Defaults to \code{NULL}.
#'   Cannot be supplied together with \code{group}.
#' @param top_level_only Logical. If \code{TRUE} (default), excludes
#'   descendant folders beneath an already matched parent folder
#'   for the same security group. Applies only to group-based searches.
#' @param config_path Character string. Path to the configuration file.
#'   Defaults to \code{"config.R"}.
#'
#' @return A data frame with columns:
#'   \describe{
#'     \item{group_name}{Name of the matching security group.}
#'     \item{folder_path}{Full path to the matching folder.}
#'     \item{inheritance_broken}{Logical. Whether the folder has
#'       permission inheritance disabled.}
#'   }
#'
#' @details
#' ACL entries may represent explicit or inherited permissions.
#' The presence of a security group in an ACL does not necessarily
#' establish effective user access. Deny rules, nested groups and
#' network share permissions may affect actual access.
#'
#' Recursive scans of large network shares may take considerable time.
#'
#' @author Mike McMahon, \email{Mike.McMahon@@dfo-mpo.gc.ca}
#' @seealso
#'   \code{\link{getSecurityGroups}},
#'   \code{\link{getSecurityGroupMembers}}
#' @export
#'
#' @examples
#' \dontrun{
#' folders <- getFolderPermissions(group = "SCI EXAMPLE")
#'
#' folders <- getFolderPermissions(
#'   group = "SCI EXAMPLE",
#'   top_level_only = FALSE
#' )
#'
#' groups <- getFolderPermissions(
#'   folder = "\\\\server.example.ca\\Science\\ExampleDivision"
#' )
#' }

getFolderPermissions <- function(group = NULL, folder = NULL, top_level_only = TRUE, config_path = "config.R") {

  env <- new.env(parent = baseenv())
  sys.source(config_path, envir = env)
  config <- env$config

  if (!is.null(folder) && !is.null(group)) {
    stop("Specify either 'group' or 'folder', not both.")
  }

  if (!is.null(folder)) {
    if (!is.character(folder) || length(folder) != 1L ||
        is.na(folder) || !nzchar(folder)) {
      stop("'folder' must be a single, non-empty path.")
    }

    if (!dir.exists(folder)) {
      stop("Folder does not exist or is inaccessible: ", folder)
    }
  }

  if (is.null(group)) {
    groups <- getSecurityGroups(config_path)
    group <- groups$group_name
  }

  if (!is.character(group) || !length(group) ||
      anyNA(group) || any(!nzchar(group))) {
    stop("'group' must contain valid security group names.")
  }


  keep_top_level_folders <- function(x) {

    x <- x[order(x$group_name, nchar(x$folder_path)), ]
    keep <- rep(TRUE, nrow(x))

    for (i in seq_len(nrow(x))) {

      same_group <- which(x$group_name == x$group_name[i])

      shorter_paths <- same_group[nchar(x$folder_path[same_group]) < nchar(x$folder_path[i])]

      if (length(shorter_paths) > 0) {

        parent_exists <- any(startsWith(x$folder_path[i], paste0(x$folder_path[shorter_paths], "\\")))

        if (parent_exists) {
          keep[i] <- FALSE
        }
      }
    }

    x[keep, ]
  }

  ps_quote <- function(x) {
    paste0("'", gsub("'", "''", x, fixed = TRUE), "'")
  }

  ps <- c(
    "$ErrorActionPreference = 'Stop'",
    sprintf(
      "$managedGroups = @(%s)",
      paste(ps_quote(group), collapse = ",")
    ),
    "$results = @()"
  )

  if (is.null(folder)) {

    roots <- config$folder_roots

    if (!is.character(roots) || !length(roots) || anyNA(roots) || any(!nzchar(roots))) {
      stop("config$folder_roots must contain valid folder paths.")
    }

    ps <- c(ps, sprintf("$roots = @(%s)", paste(ps_quote(roots), collapse = ",")),
      "$folders = foreach ($root in $roots) {",
      "  Get-ChildItem -LiteralPath $root -Directory -Recurse -ErrorAction SilentlyContinue -WarningAction SilentlyContinue 3>$null",
      "}")
  } else {
    ps <- c(ps, sprintf("$folders = @(Get-Item -LiteralPath %s)", ps_quote(folder)))
  }

  csv_file <- tempfile(fileext = ".csv")
  ps <- c(
    ps,
    "$results = foreach ($item in $folders) {",
    "  $folderPath = $item.FullName",
    "  try {",
    "    $acl = Get-Acl -LiteralPath $folderPath -ErrorAction Stop",
    "    foreach ($access in $acl.Access) {",
    "      $groupName = ($access.IdentityReference.Value -split '\\\\', 2)[-1]",
    "      if ($groupName -in $managedGroups) {",
    "        [PSCustomObject]@{",
    "          group_name = $groupName",
    "          folder_path = $folderPath",
    "          inheritance_broken = $acl.AreAccessRulesProtected",
    "        }",
    "      }",
    "    }",
    "  }",
    "  catch {",
    "    Write-Warning $_.Exception.Message",
    "  }",
    "}",
    "$results |",
    "  Sort-Object group_name, folder_path -Unique |",
    sprintf(
      "  Export-Csv -LiteralPath '%s' -NoTypeInformation -Encoding UTF8",
      gsub("'", "''", csv_file, fixed = TRUE)
    )
  )

  f <- tempfile(fileext = ".ps1")

  on.exit(unlink(c(f, csv_file)), add = TRUE)

  writeLines(ps, f)

  status <- suppressWarnings(
    system2(
      "powershell",
      c("-NoProfile", "-File", shQuote(f)),
      stdout = FALSE,
      stderr = FALSE
    )
  )

  if (status != 0L) {
    stop("PowerShell execution failed.")
  }

  if (!file.exists(csv_file) || file.size(csv_file) == 0L) {
    return(data.frame(
      group_name = character(),
      folder_path = character(),
      inheritance_broken = logical()
    ))
  }

  out <- utils::read.csv(csv_file)
  out$inheritance_broken <- as.logical(out$inheritance_broken)

  if (is.null(folder) && top_level_only && nrow(out) > 0L) {
    out <- keep_top_level_folders(out)
  }

  out <- out[
    order(
      out$group_name,
      out$folder_path,
      out$inheritance_broken
    ),
    ,
    drop = FALSE
  ]

  return(out)
}
