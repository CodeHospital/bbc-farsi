require "zlib"

# Puts story pictures into one zip, in story order, each with its caption
# beside it: 01.jpg and 01.txt, 02.jpg and 02.txt… A caption is the text to
# paste when sharing the picture (StoryZip.caption).
#
# Files are stored as they are: JPEGs don't get smaller when compressed, and
# it needs no extra gem. Written under another name first, so a half-written
# zip is never used.
module StoryZip
  class Error < StandardError; end

  Entry = Data.define(:picture, :caption)

  # Instagram's caption limit, the lowest of the apps it is shared to.
  CAPTION_LENGTH = 2200
  # Zip's own limit without the zip64 extension; a part is far below it.
  MAX_BYTES = 0xFFFF_FFFF
  # Marks the file names as UTF-8 (they are ASCII, but it costs nothing).
  UTF8_FLAG = 0x0800

  module_function

  # Headline with hashtags, story text, short link and source, as in the
  # WhatsApp and Instagram posts.
  def caption(translation) = SocialPostText.build(translation, max_length: CAPTION_LENGTH)

  def build(entries, output_path)
    raise Error, "no pictures" if entries.empty?

    output_path = Pathname(output_path)
    partial = output_path.dirname.join("#{output_path.basename}.#{SecureRandom.hex(4)}.part")
    write(files(entries), partial)
    File.rename(partial, output_path)
    output_path
  ensure
    FileUtils.rm_f(partial) if partial
  end

  def base_name(index, total) = format("%0#{[ total.to_s.size, 2 ].max}d", index + 1)

  # [name, bytes] for every file in the zip; captions are UTF-8 text.
  def files(entries)
    entries.each_with_index.flat_map do |entry, index|
      name = base_name(index, entries.size)
      [ [ "#{name}.jpg", File.binread(entry.picture) ], [ "#{name}.txt", entry.caption.to_s.encode("UTF-8").b ] ]
    end
  end

  def write(files, path)
    time = dos_time(Time.current)
    entries = []
    File.open(path, "wb") do |zip|
      files.each do |name, data|
        entry = { name:, crc: Zlib.crc32(data), size: data.bytesize, offset: zip.pos }
        raise Error, "zip too large" if entry[:offset] + entry[:size] > MAX_BYTES

        zip.write([ 0x04034b50, 10, UTF8_FLAG, 0, *time, entry[:crc], entry[:size], entry[:size], name.bytesize, 0 ].pack("VvvvvvVVVvv"), name, data)
        entries << entry
      end

      directory_start = zip.pos
      entries.each do |entry|
        zip.write([ 0x02014b50, 20, 10, UTF8_FLAG, 0, *time, entry[:crc], entry[:size], entry[:size],
                    entry[:name].bytesize, 0, 0, 0, 0, 0, entry[:offset] ].pack("VvvvvvvVVVvvvvvVV"), entry[:name])
      end
      directory_size = zip.pos - directory_start
      zip.write([ 0x06054b50, 0, 0, entries.size, entries.size, directory_size, directory_start, 0 ].pack("VvvvvVVv"))
    end
  end

  # Zip stores local time as two 16-bit MS-DOS numbers: [time, date].
  def dos_time(time)
    [ (time.hour << 11) | (time.min << 5) | (time.sec / 2),
      ((time.year - 1980) << 9) | (time.month << 5) | time.day ]
  end
end
