# frozen_string_literal: true

require 'aws-sdk-s3'

module LetterOpenerWeb
  # S3-based Letter implementation
  #
  # Stores and retrieves letters from Amazon S3 instead of the local filesystem.
  # This enables multi-instance deployments (Heroku, containers, etc.)
  class S3Letter
    include LetterOpenerWeb::LetterInterface

    def self.aws_client
      @aws_client ||= Aws::S3::Client.new(
        access_key_id: LetterOpenerWeb.config.aws_access_key_id,
        secret_access_key: LetterOpenerWeb.config.aws_secret_access_key,
        region: LetterOpenerWeb.config.aws_region
      )
    end

    def self.bucket
      LetterOpenerWeb.config.aws_bucket
    end

    def self.bucket_prefix
      LetterOpenerWeb.config.aws_bucket_prefix
    end

    def self.search
      response = aws_client.list_objects_v2(
        bucket: bucket,
        delimiter: '/',
        prefix: "#{bucket_prefix}/"
      )

      letters = response.common_prefixes.map do |prefix|
        id = prefix.prefix.delete_prefix("#{bucket_prefix}/").delete_suffix('/')

        # Get the last modified time from one of the files in this letter
        obj = aws_client.list_objects_v2(
          bucket: bucket,
          prefix: prefix.prefix,
          max_keys: 1
        ).contents.first

        new(id: id, sent_at: obj&.last_modified || Time.now)
      end

      letters.sort_by(&:sent_at).reverse
    end

    def self.find(id)
      new(id: id)
    end

    def self.destroy_all
      response = aws_client.list_objects_v2(
        bucket: bucket,
        prefix: "#{bucket_prefix}/"
      )

      return if response.contents.empty?

      objects_to_delete = response.contents.map { |obj| { key: obj.key } }

      aws_client.delete_objects(
        bucket: bucket,
        delete: { objects: objects_to_delete }
      )
    end

    attr_reader :id, :sent_at

    def initialize(params)
      @id = params.fetch(:id)
      @sent_at = params[:sent_at]
    end

    def headers
      html = read_file('rich') if file_exists?('rich')
      html ||= read_file('plain')

      return 'UNABLE TO PARSE HEADERS' if html.blank?

      match_data = html.match(%r{<body>\s*<div[^>]+id="container">\s*<div[^>]+id="message_headers">\s*(<dl>.+</dl>)}m)
      return remove_attachments_link(match_data[1]).html_safe if match_data && match_data[1].present?

      'UNABLE TO PARSE HEADERS'
    end

    def plain_text
      @plain_text ||= adjust_link_targets(read_file('plain'))
    end

    def rich_text
      @rich_text ||= adjust_link_targets(read_file('rich'))
    end

    def attachments
      @attachments ||= begin
        response = aws_client.list_objects_v2(
          bucket: self.class.bucket,
          prefix: "#{self.class.bucket_prefix}/#{id}/attachments/"
        )

        response.contents.each_with_object({}) do |obj, hash|
          filename = File.basename(obj.key)
          # Generate presigned URL valid for 1 week
          hash[filename] = presigned_url(obj.key)
        end
      end
    end

    def delete
      return unless valid?

      response = aws_client.list_objects_v2(
        bucket: self.class.bucket,
        prefix: "#{self.class.bucket_prefix}/#{id}/"
      )

      return if response.contents.empty?

      objects_to_delete = response.contents.map { |obj| { key: obj.key } }

      aws_client.delete_objects(
        bucket: self.class.bucket,
        delete: { objects: objects_to_delete }
      )
    end

    def valid?
      file_exists?('rich') || file_exists?('plain')
    end

    def to_param
      id
    end

    def default_style
      file_exists?('rich') ? 'rich' : 'plain'
    end

    def send_attachment(controller, filename)
      return unless attachments.key?(filename)

      response = aws_client.get_object(
        bucket: self.class.bucket,
        key: "#{self.class.bucket_prefix}/#{id}/attachments/#{filename}"
      )

      content = response.body.read
      content_type = response.content_type || 'application/octet-stream'

      controller.send_data(content, filename: filename, type: content_type, disposition: 'inline')
    rescue Aws::S3::Errors::NoSuchKey
      nil
    end

    private

    def aws_client
      self.class.aws_client
    end

    def read_file(style)
      response = aws_client.get_object(
        bucket: self.class.bucket,
        key: "#{self.class.bucket_prefix}/#{id}/#{style}.html"
      )
      response.body.read
    rescue Aws::S3::Errors::NoSuchKey
      ''
    end

    def file_exists?(style)
      aws_client.head_object(
        bucket: self.class.bucket,
        key: "#{self.class.bucket_prefix}/#{id}/#{style}.html"
      )
      true
    rescue Aws::S3::Errors::NotFound, Aws::S3::Errors::NoSuchKey
      false
    end

    def presigned_url(key)
      signer = Aws::S3::Presigner.new(client: aws_client)
      signer.presigned_url(
        :get_object,
        bucket: self.class.bucket,
        key: key,
        expires_in: 7 * 24 * 60 * 60 # 1 week
      )
    end

    def remove_attachments_link(headers)
      xml = REXML::Document.new(headers)
      label_element = xml.root.elements.find { |e| e.get_text&.value&.match?(/attachments:/i) }

      if label_element
        xml.root.delete_element(label_element.next_element)
        xml.root.delete_element(label_element)
      end

      xml.to_s
    end

    def adjust_link_targets(contents)
      return contents if contents.blank?

      contents.scan(%r{<a\s[^>]+>(?:.|\s)*?</a>}).each do |link|
        fixed_link = fix_link_html(link)
        xml = REXML::Document.new(fixed_link).root
        next if xml.attributes['href'] =~ /(plain|rich).html/

        xml.attributes['target'] = '_blank'
        xml.add_text('') unless xml.text
        contents.gsub!(link, xml.to_s)
      end
      contents
    end

    def fix_link_html(link_html)
      link_html.dup.tap do |fixed_link|
        fixed_link.gsub!('<br>', '<br/>')
        fixed_link.scan(/<img(?:[^>]+?)>/).each do |img|
          fixed_img = img.dup
          fixed_img.gsub!(/>$/, '/>') unless img =~ %r{/>$}
          fixed_link.gsub!(img, fixed_img)
        end
      end
    end
  end
end
