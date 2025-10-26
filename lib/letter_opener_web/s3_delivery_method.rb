# frozen_string_literal: true

require 'letter_opener'

module LetterOpenerWeb
  class S3DeliveryMethod < LetterOpener::DeliveryMethod
    def deliver!(mail)
      location = create_location
      message = S3Message.new(mail, location: location)
      message.render
    end

    private

    def create_location
      location = File.join(settings[:location], "#{Time.now.to_i}_#{SecureRandom.hex(16)}")
      FileUtils.mkdir_p(location)
      location
    end
  end
end
