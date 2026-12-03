require "open3"

# Turns story pictures into one silent MP4: each is shown for SECONDS_PER_STORY
# with a fade, and a progress bar fills from the right (Persian reading order).
#
# Each picture becomes its own clip and the clips are then joined, so memory
# use doesn't grow with the number of stories. Runs at low CPU priority.
module StoryVideo
  class Error < StandardError; end

  SECONDS_PER_STORY = 4
  FRAMES_PER_SECOND = 25
  # Caps a full part (StoryAnimation::STORIES_PER_PART) well under Telegram's 50 MB.
  MAX_BITRATE_KBPS = 1500
  BAR_HEIGHT = 8
  FFMPEG_TIMEOUT = 120 # seconds per command

  module_function

  def build(picture_paths, output_path)
    raise Error, "no pictures" if picture_paths.empty?

    Dir.mktmpdir("story-video") do |directory|
      clips = picture_paths.each_with_index.map do |picture, index|
        File.join(directory, "#{index}.mp4").tap { |clip| build_clip(picture, clip, index, picture_paths.size) }
      end
      list = File.join(directory, "clips.txt")
      File.write(list, clips.map { |clip| "file '#{clip}'\n" }.join)
      ffmpeg("-f", "concat", "-safe", "0", "-i", list, "-c", "copy", "-movflags", "+faststart", output_path.to_s)
    end
    output_path
  end

  def build_clip(picture, clip, index, total)
    seconds = SECONDS_PER_STORY
    video_length = seconds * total
    filter = "[0:v]fade=t=in:d=0.3,fade=t=out:st=#{seconds - 0.3}:d=0.3[picture];" \
             "[picture][1:v]overlay=x='W-W*(#{index * seconds}+t)/#{video_length}':y=0:shortest=1,scale=out_range=tv,format=yuv420p[out]"
    ffmpeg("-loop", "1", "-framerate", FRAMES_PER_SECOND.to_s, "-t", seconds.to_s, "-i", picture.to_s,
           "-f", "lavfi", "-t", seconds.to_s, "-i", "color=c=0xdd3333:s=#{StoryPicture::WIDTH}x#{BAR_HEIGHT}:r=#{FRAMES_PER_SECOND}",
           "-filter_complex", filter, "-map", "[out]", "-c:v", "libx264", "-preset", "veryfast", "-crf", "24",
           "-maxrate", "#{MAX_BITRATE_KBPS}k", "-bufsize", "#{MAX_BITRATE_KBPS}k", "-threads", "1", clip)
  end

  def ffmpeg(*arguments)
    command = [ "nice", "-n", "15", "timeout", FFMPEG_TIMEOUT.to_s ]
    command = command.first(3) unless timeout_available?
    output, status = Open3.capture2e(*command, "ffmpeg", "-hide_banner", "-loglevel", "error", "-nostdin", "-y", *arguments)
    raise Error, "ffmpeg failed: #{output.last(500)}" unless status.success?
  end

  # coreutils' `timeout` is in the Docker image but not on macOS.
  def timeout_available? = File.executable?("/usr/bin/timeout")
end
