Pod::Spec.new do |s|
  s.name             = 'bass_player'
  s.version          = '0.1.0'
  s.summary          = 'iOS AVPlayer backend for bass_player.'
  s.homepage         = 'https://github.com/KevinllBin/CyShineMusic'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'CyShineMusic' => 'dev@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'
  s.swift_version = '5.0'
end
