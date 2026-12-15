classifyLocation <- function(location, display_name, config) {

  if (length(location) != length(display_name)) {
    stop("location and display_name must have equal lengths")
  }

  result <- rep("OTHER", length(location))

  for (pattern in names(config$location_rules)) {

    matches <- grepl(
      pattern,
      location,
      ignore.case = TRUE
    )

    result[which(matches)] <- config$location_rules[[pattern]]
  }

  for (pattern in names(config$location_overrides)) {

    matches <- grepl(
      pattern,
      display_name,
      ignore.case = TRUE
    )

    result[which(matches)] <- config$location_overrides[[pattern]]
  }

  return(result)
}
