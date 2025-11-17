library(tidyverse)
library(glue)
library(fs)
library(curl)

root      <- "https://storage.googleapis.com/nutrition5k_dataset/nutrition5k_dataset/imagery/realsense_overhead"
side_base <- "https://storage.googleapis.com/nutrition5k_dataset/nutrition5k_dataset/imagery/side_angles"
dir_out   <- "nutrition5k_rgb"; dir_create(dir_out)
meta_path <- file.path("nutrition5k_rgb", "dish_metadata_cafe1.csv")
truth_csv <- file.path("nutrition5k_rgb", "truth_nutritional_content.csv")

set.seed(995) #other seeds for the 3 sets 123, 321, 995

# 1) Load metadata (columns: dish_id, total_calories, total_mass, total_fat, total_carb, total_protein)
lines <- readr::read_lines(meta_path)
parts <- strsplit(lines, ",", fixed = TRUE)
parts <- parts[lengths(parts) >= 6]
getf  <- function(i) vapply(parts, `[`, "", i)

meta <- tibble::tibble(
  id       = getf(1),
  kcal     = suppressWarnings(as.numeric(getf(2))),  # total_calories
  fat      = suppressWarnings(as.numeric(getf(4))),  # total_fat
  carbs    = suppressWarnings(as.numeric(getf(5))),  # total_carb
  proteins = suppressWarnings(as.numeric(getf(6)))   # total_protein
) |>
  filter(!is.na(kcal)) |>
  mutate(
    group = case_when(
      kcal >= 49  & kcal <= 100 ~ "49-100",
      kcal >= 101 & kcal <= 299 ~ "101-299",
      kcal >= 300 & kcal <= 499 ~ "300-499",
      kcal >= 500 & kcal <= 699 ~ "500-699",
      kcal >= 700 & kcal <= 999 ~ "700-999",
      TRUE ~ NA_character_
    )
  )

# Avoid NSE: use base subsetting to drop NA groups
meta <- meta[!is.na(meta$group), , drop = FALSE]

# 2) Select up to 10 dishes per kcal group, requiring RGB and both videos to exist remotely
bins <- c("49-100","101-299","300-499","500-699","700-999")
remote_exists <- function(url) {
  h <- tryCatch(curl_fetch_memory(url, handle = new_handle(nobody = TRUE)), error = function(e) NULL)
  !is.null(h) && h$status_code == 200
}
pick_per_group <- function(g) {
  cand <- meta[meta$group == g, , drop = FALSE]
  ids  <- sample(cand$id)
  picked <- character(0)
  for (id in ids) {
    url_rgb <- glue("{root}/{id}/rgb.png")
    url_a   <- glue("{side_base}/{id}/camera_A.h264")
    url_b   <- glue("{side_base}/{id}/camera_B.h264")
    ok <- remote_exists(url_rgb) && remote_exists(url_a) && remote_exists(url_b)
    if (ok) picked <- c(picked, id)
    if (length(picked) == 10) break
  }
  if (length(picked) < 10) message(glue("Warning: group {g} has only {length(picked)} IDs with RGB + camera_A + camera_B available (required 10)."))
  tibble::tibble(id = picked, group = g)
}

selected <- map_dfr(bins, pick_per_group)

# 3) Download/overwrite RGB files
dl_tbl <- selected |>
  mutate(
    url  = glue("{root}/{id}/rgb.png"),
    dest = glue("{dir_out}/{id}_rgb.png")
  ) |>
  rowwise() |>
  mutate(downloaded = tryCatch({ download.file(url, dest, mode = "wb", quiet = TRUE); TRUE }, error = function(e) FALSE)) |>
  ungroup()

print(dl_tbl |> select(id, url, dest, downloaded), n = Inf)

# 4) Update truth_nutritional_content.csv (only for successful downloads)
downloaded_ids <- dl_tbl |> filter(downloaded) |> pull(id)
  new_truth <- meta |>
    filter(id %in% downloaded_ids) |>
    transmute(
      model = "ground_truth",
      picture = paste0(id, "_rgb"),
      kcal, carbs, proteins, fat,
      fibres = NA_real_,
      description = "Ground truth nutritional values"
    )

out <- new_truth

readr::write_csv(out, truth_csv)
cat("\nUpdated:", truth_csv, "with", nrow(new_truth), "ground_truth rows.\n")
