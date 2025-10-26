# frozen_string_literal: true

require 'letter_opener'

module LetterOpenerWeb
  # Extends LetterOpener::Message to upload email content to S3
  #
  # This class intercepts the message delivery and uploads the generated
  # HTML files and attachments to S3 instead of keeping them on local disk.
  class S3Message < LetterOpener::Message
    def render
      # Call parent to generate the HTML files locally first
      super

      # Upload to S3
      upload_to_s3

      # Clean up local files after uploading
      cleanup_local_files
    end

    private

    attr_reader :location

    def upload_to_s3
      upload_html_files
      upload_attachments
    end

    def upload_html_files
      %w[rich plain].each do |style|
        file_path = "#{location}/#{style}.html"
        next unless File.exist?(file_path)

        s3_key = "#{bucket_prefix}/#{letter_id}/#{style}.html"
        upload_file(file_path, s3_key, 'text/html')
      end
    end

    def upload_attachments
      attachments_dir = "#{location}/attachments"
      return unless Dir.exist?(attachments_dir)

      Dir.glob("#{attachments_dir}/*").each do |file_path|
        filename = File.basename(file_path)
        s3_key = "#{bucket_prefix}/#{letter_id}/attachments/#{filename}"
        content_type = detect_content_type(file_path)
        upload_file(file_path, s3_key, content_type)
      end
    end

    def upload_file(file_path, s3_key, content_type)
      File.open(file_path, 'rb') do |file|
        aws_client.put_object(
          bucket: bucket,
          key: s3_key,
          body: file,
          content_type: content_type
        )
      end
    end

    def cleanup_local_files
      FileUtils.rm_rf(location)
    end

    def letter_id
      @letter_id ||= File.basename(location)
    end

    def aws_client
      @aws_client ||= Aws::S3::Client.new(
        access_key_id: LetterOpenerWeb.config.aws_access_key_id,
        secret_access_key: LetterOpenerWeb.config.aws_secret_access_key,
        region: LetterOpenerWeb.config.aws_region
      )
    end

    def bucket
      LetterOpenerWeb.config.aws_bucket
    end

    def bucket_prefix
      LetterOpenerWeb.config.aws_bucket_prefix
    end

    def detect_content_type(file_path)
      # Try Marcel if available (comes with Rails/ActiveStorage)
      if defined?(Marcel)
        Marcel::MimeType.for(Pathname.new(file_path))
      else
        # Fallback: let S3 detect or use generic binary
        'application/octet-stream'
      end
    rescue StandardError
      'application/octet-stream'
    end
  end
end
