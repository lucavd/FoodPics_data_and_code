# Extract the last 5 frames from a specific video into test_frame_number/
# Video: nutrition5k_stereo/dish_1559844490_camera_A.h264

# Requirements:
# - ffmpeg must be installed and available on PATH

in_file <- "nutrition5k_stereo/dish_1559844490_camera_A.h264"
out_dir <- "test_frame_number"

# Check input
if (!file.exists(in_file)) {
  stop(sprintf("Input video not found: %s\nMake sure the file exists before running this script.", in_file))
}

# Ensure output directory
if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# Locate ffmpeg
ffmpeg <- unname(Sys.which("ffmpeg"))
if (!nzchar(ffmpeg)) stop("ffmpeg not found on PATH. Install it and ensure it's accessible.")

# Build args to extract the last 5 frames in original time order using reverse/select/reverse
# Explanation:
#  - reverse               : reverse the stream (last frame becomes first)
#  - select=lte(n\,4)     : keep the first 5 frames of the reversed stream (n = 0..4)
#  - reverse               : reverse again to restore chronological order
#  - -vsync 0              : write one image per frame without duplication

args <- c(
  "-y", "-loglevel", "error",
  "-i", in_file,
  "-vf", "reverse,select=lte(n\\,4),reverse",
  "-vsync", "0",
  file.path(out_dir, "last5_%02d.png")
)

status <- system2(ffmpeg, args = args, stdout = FALSE, stderr = FALSE)
if (status != 0) {
  stop("ffmpeg failed to extract frames.")
} else {
  message("Done. Frames written to ", normalizePath(out_dir, winslash = "/", mustWork = FALSE))
}
