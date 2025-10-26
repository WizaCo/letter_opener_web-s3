# LetterOpenerWeb::S3

Amazon S3 storage backend for [letter_opener_web](https://github.com/fgrehm/letter_opener_web).

This gem allows you to store email letters and attachments on Amazon S3 instead of the local filesystem, enabling multi-instance deployments on platforms like Heroku, Kubernetes, or any containerized environment.

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'letter_opener_web'
gem 'letter_opener_web-s3'
```

And then execute:

```bash
bundle install
```

## Configuration

### 1. Configure AWS Credentials

Set up your AWS credentials and S3 bucket in your Rails configuration file (e.g., `config/environments/development.rb`):

```ruby
# Require the gem first
require 'letter_opener_web_s3'

LetterOpenerWeb.configure do |config|
  # Use the S3 storage backend
  config.letter_class = LetterOpenerWeb::S3Letter

  # AWS Configuration
  config.aws_access_key_id = ENV['AWS_ACCESS_KEY_ID']
  config.aws_secret_access_key = ENV['AWS_SECRET_ACCESS_KEY']
  config.aws_region = 'us-east-1'
  config.aws_bucket = 'my-app-development-emails'
end
```

### 2. Configure ActionMailer

Update your ActionMailer configuration to use the S3 delivery method:

```ruby
config.action_mailer.delivery_method = :letter_opener_web_s3
```

### 3. Set up AWS IAM Policy

Create an IAM user with the following policy (replace `YOUR-BUCKET-NAME` with your actual bucket name):

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:GetObject",
        "s3:DeleteObject",
        "s3:ListBucket"
      ],
      "Resource": [
        "arn:aws:s3:::YOUR-BUCKET-NAME",
        "arn:aws:s3:::YOUR-BUCKET-NAME/*"
      ]
    }
  ]
}
```

### 4. Create S3 Bucket

Make sure your S3 bucket exists and is accessible with the provided credentials. The bucket should be private (not publicly accessible).

## How It Works

When an email is sent through your application:

1. The email is rendered as HTML files (plain and rich versions) by letter_opener
2. These files and any attachments are uploaded to your S3 bucket under the `letters/` prefix
3. The local files are cleaned up after upload
4. When viewing emails in the web interface:
   - HTML content is fetched from S3
   - Attachments are served via presigned URLs (valid for 1 week)

## Storage Structure

Emails are stored in S3 with the following structure:

```
YOUR-BUCKET-NAME/
└── letters/
    ├── {timestamp_id_1}/
    │   ├── plain.html
    │   ├── rich.html
    │   └── attachments/
    │       ├── file1.pdf
    │       └── file2.jpg
    └── {timestamp_id_2}/
        └── ...
```

## Features

- **Presigned URLs**: Attachments are accessed via presigned S3 URLs (valid for 7 days)
- **Automatic Cleanup**: Local files are removed after S3 upload to save disk space
- **Newest First**: Letters are sorted by creation date (newest first)
- **Full CRUD**: All operations (create, read, delete) work through S3 API

## Security Considerations

- Always use IAM credentials with minimal required permissions
- Keep your S3 bucket private (not publicly accessible)
- Store AWS credentials in environment variables, never commit them to version control
- Consider using IAM roles if running on AWS infrastructure (EC2, ECS, etc.)

## Development vs Production

While this gem is primarily designed for development environments where letter_opener_web is used, it can also be useful in staging environments for testing email functionality across multiple application instances.

**Note**: For production email delivery, use a proper email service provider (SendGrid, Mailgun, AWS SES, etc.) instead of letter_opener_web.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
