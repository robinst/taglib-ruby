# frozen-string-literal: true

require File.join(File.dirname(__FILE__), 'helper')

class TestID3v2Memory < Test::Unit::TestCase
  N = 1000

  # Create the file in a separate method so that no reference to it
  # remains in the caller's frame, allowing GC to collect it.
  def id3v2_tag_without_file_reference
    TagLib::MPEG::File.new('test/data/sample.mp3', false).id3v2_tag
  end

  context 'TagLib::ID3v2' do
    setup do
      @file = TagLib::MPEG::File.new('test/data/sample.mp3', false)
      @tag = @file.id3v2_tag
      @apic = @tag.frame_list('APIC').first
    end

    should 'not corrupt memory with FrameList' do
      N.times do
        @tag.frame_list
      end
    end

    should 'not corrupt memory with ByteVector' do
      data = nil
      N.times do
        data = @apic.picture
      end
      N.times do
        @apic.picture = data
      end
    end

    should 'not corrupt memory with StringList' do
      txxx = @tag.frame_list('TXXX').first
      N.times do
        txxx.field_list
      end
      N.times do
        txxx.field_list = %w[one two three]
      end
    end

    should 'not segfault when tag is deleted along with file' do
      @file = nil
      @tag = nil
      @apic = nil
      # Conservative GC may keep a stale reference to a file alive, so
      # use several files and check that at least one is collected.
      tags = Array.new(10) { id3v2_tag_without_file_reference }
      deleted = 0
      N.times do
        GC.start
        tags.reject! do |tag|
          tag.title
          false
        rescue StandardError => e
          assert_equal 'ObjectPreviouslyDeleted', e.class.to_s
          deleted += 1
          true
        end
        break if tags.empty?
      end
      raise 'GC did not delete file, unsure if test was successful.' if deleted.zero?
    end

    should 'not segfault when audio properties are deleted along with file' do
      file = TagLib::MPEG::File.new('test/data/crash.mp3', true)
      properties = file.audio_properties
      file.close
      begin
        N.times do
          GC.start
          properties.bitrate
        end
      rescue StandardError => e
        assert_equal 'ObjectPreviouslyDeleted', e.class.to_s
      else
        raise 'GC did not delete file, unsure if test was successful.'
      end
    end

    should 'not throw when adding frame via Tag.add_frame' do
      tcom = TagLib::ID3v2::TextIdentificationFrame.new('TCOM', TagLib::String::Latin1)
      tcom.text = 'Some composer'
      @tag.add_frame tcom
      # the following leads to an ObjectPreviouslyDeleted error (see Issue #8)
      assert_nothing_raised do
        @tag.frame_list.find { |fr| fr.frame_id == 'TCOM' }
      end
    end

    teardown do
      if @file
        @file.close
        @file = nil
      end
    end
  end
end
