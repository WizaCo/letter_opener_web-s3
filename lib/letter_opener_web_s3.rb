# frozen_string_literal: true

require 'letter_opener_web'
require 'letter_opener_web/s3_letter'
require 'letter_opener_web/s3_message'
require 'letter_opener_web/s3_delivery_method'

# Add S3-specific configuration to LetterOpenerWeb::Config immediately
LetterOpenerWeb::Config.class_eval do
  attr_accessor :aws_access_key_id,
                :aws_secret_access_key,
                :aws_region,
                :aws_bucket
  attr_writer :aws_bucket_prefix

  def aws_bucket_prefix
    @aws_bucket_prefix ||= 'letters'
  end
end

module LetterOpenerWeb
  module S3
    class Railtie < Rails::Railtie
      initializer 'letter_opener_web_s3.configure' do
        # Register custom delivery method that uses S3DeliveryMethod
        ActionMailer::Base.add_delivery_method(
          :letter_opener_web_s3,
          LetterOpenerWeb::S3DeliveryMethod,
          location: Rails.root.join('tmp', 'letter_opener')
        )
      end
    end
  end
end
