# frozen_string_literal: true

ENV['GKS_WSTYPE'] ||= '100'

require 'bundler/setup'
Bundler.require(:test)

require 'test/unit'

module GRCallAssertions
  def capture_gr_calls(name)
    methods = GR.singleton_class
    original = GR.method(name)
    defined_here = methods.public_instance_methods(false).include?(name)
    methods.remove_method(name) if defined_here

    calls = []
    methods.define_method(name) { |*arguments| calls << arguments }
    yield
    calls
  ensure
    methods.remove_method(name)
    methods.define_method(name, original) if defined_here
  end
end
