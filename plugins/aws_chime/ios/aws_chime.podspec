Pod::Spec.new do |s|
  s.name             = 'aws_chime'
  s.version          = '0.0.1'
  s.summary          = 'Flutter plugin wrapping the Amazon Chime SDK for audio meetings.'
  s.description      = <<-DESC
    Bridges Flutter (Dart) to the Amazon Chime SDK on iOS via MethodChannel and
    EventChannel. Handles meeting join/leave, mute/unmute, speaker toggle, and
    all audio session lifecycle callbacks.
  DESC
  s.homepage         = 'https://hipster-inc.ai'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Hipster Inc' => 'dev@hipster-inc.ai' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'

  s.dependency 'Flutter'
  s.dependency 'AmazonChimeSDK',      '~> 0.27.0'
  s.dependency 'AmazonChimeSDKMedia', '~> 0.25.0'

  s.platform    = :ios, '13.0'
  s.swift_version = '5.0'

  s.pod_target_xcconfig = {
    'DEFINES_MODULE'                       => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386',
    'ENABLE_BITCODE'                       => 'NO',
  }
end
