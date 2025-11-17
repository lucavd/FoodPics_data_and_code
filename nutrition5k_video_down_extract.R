library(curl)
library(readr)

# Derive dish IDs from truth CSV (fallback to PNGs if CSV doesn't exist)
truth_csv <- "nutrition5k_rgb/truth_nutritional_content.csv"
if (file.exists(truth_csv)) {
  truth <- readr::read_csv(truth_csv, show_col_types = FALSE)
  dish_ids <- truth$picture[truth$model == "ground_truth"]
  dish_ids <- sub("_rgb$", "", dish_ids)
} else {
  existing_files <- list.files("nutrition5k_rgb", pattern = "^dish_.*_rgb\\.png$", full.names = FALSE)
  dish_ids <- sub("_rgb\\.png$", "", existing_files)
}
dish_ids <- unique(dish_ids)

# Create directories
dir.create("nutrition5k_stereo", showWarnings = FALSE)
dir.create("nutrition5k_stereo/stereo_images", showWarnings = FALSE)

base_url <- "https://storage.googleapis.com/nutrition5k_dataset/nutrition5k_dataset/imagery/side_angles"

# Download camera_A.h264 and camera_B.h264 files
cameras <- c("camera_A", "camera_B")

remote_exists <- function(url) {
  h <- tryCatch(curl_fetch_memory(url, handle = new_handle(nobody = TRUE)), error = function(e) NULL)
  !is.null(h) && h$status_code == 200
}

for (camera in cameras) {
  cat(sprintf("Downloading %s.h264 files...\n", camera))
  for (dish_id in dish_ids) {
    url <- sprintf("%s/%s/%s.h264", base_url, dish_id, camera)
    dest_file <- sprintf("nutrition5k_stereo/%s_%s.h264", dish_id, camera)

    if (!remote_exists(url)) {
      cat(sprintf("Skipping %s (%s) - remote not found.\n", dish_id, camera))
      next
    }

    cat(sprintf("Downloading %s (%s)...", dish_id, camera))

    tryCatch({
      download.file(url, dest_file, mode = "wb", quiet = TRUE)
      if (file.exists(dest_file) && file.info(dest_file)$size > 0) {
        cat(" ✓\n")
      } else {
        cat(" ✗ (empty file)\n")
        file.remove(dest_file)
      }
    }, error = function(e) {
      cat(" ✗ (error)\n")
    })
  }
  cat("\n")
}

# Extract first and last frames using FFmpeg
cat("\n=== Extracting frames ===\n")

# Check if FFmpeg is available
ffmpeg <- unname(Sys.which("ffmpeg"))
ffmpeg_available <- nchar(ffmpeg) > 0

if (!ffmpeg_available) {
  cat("FFmpeg not found. Please install FFmpeg to extract frames.\n")
  cat("Download from: https://ffmpeg.org/download.html\n")
} else {
  # Process both camera_A and camera_B videos
  for (camera in cameras) {
    cat(sprintf("\n=== Processing %s videos ===\n", camera))
    pattern <- sprintf("_%s\\.h264$", camera)
    video_files <- list.files("nutrition5k_stereo", pattern = pattern, full.names = TRUE)

    for (video_file in video_files) {
      dish_id <- gsub(pattern, "", basename(video_file))

      cat(sprintf("Processing %s (%s)...", dish_id, camera))

      # Extract frames using system2 (cross-platform, no shell redirection)
      # Keep filenames as *_1st.png and *_last.png
      # For 'last', actually take the 3rd-last frame to avoid potential corruption on the very last frame.
      first_frame <- sprintf("nutrition5k_stereo/stereo_images/%s_%s_1st.png",  dish_id, camera)
      last_frame  <- sprintf("nutrition5k_stereo/stereo_images/%s_%s_last.png", dish_id, camera)

      args_first <- c("-y", "-loglevel", "error", "-i", video_file, "-vf", "select=eq(n\\,0)", "-vframes", "1", first_frame)
      # third-last frame: reverse stream, take frame index 2 (0-based)
      args_last  <- c("-y", "-loglevel", "error", "-i", video_file, "-vf", "reverse,select=eq(n\\,2)", "-vframes", "1", last_frame)

      result1 <- system2(ffmpeg, args = args_first, stdout = FALSE, stderr = FALSE)
      result2 <- system2(ffmpeg, args = args_last,  stdout = FALSE, stderr = FALSE)

      if (result1 == 0 && result2 == 0 && file.exists(first_frame) && file.exists(last_frame)) {
        cat(" ✓\n")
      } else {
        cat(" ✗\n")
      }
    }
  }

  # Summary
  extracted_images <- list.files("nutrition5k_stereo/stereo_images", pattern = "\\.png$")
  cat(sprintf("\nExtracted %d frame images in stereo_images/\n", length(extracted_images)))
}

cat("\nDone!")
