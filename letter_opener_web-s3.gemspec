# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name          = 'letter_opener_web-s3'
  spec.version       = '1.0.0'
  spec.authors       = ['Adnan Ali']
  spec.email         = ['adnan.ali@gmail.com']

  spec.summary       = 'Amazon S3 storage backend for letter_opener_web'
  spec.description   = 'Provides S3-based storage for letter_opener_web, enabling multi-instance deployments on Heroku, containers, and other platforms.'
  spec.homepage      = 'https://github.com/WizaCo/letter_opener_web-s3'
  spec.license       = 'MIT'

  spec.required_ruby_version = '>= 3.1.0'

  spec.files = Dir['lib/**/*', 'README.md', 'LICENSE']
  spec.require_paths = ['lib']

  spec.add_dependency 'letter_opener_web', '~> 3.0'
  spec.add_dependency 'aws-sdk-s3', '~> 1.142'

  spec.add_development_dependency 'rspec', '~> 3.0'
  spec.add_development_dependency 'rubocop', '~> 1.0'
end
