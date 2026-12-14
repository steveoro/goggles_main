# frozen_string_literal: true

require 'English'

# 'cucumber/rails' loads 'rails/test_help', which makes Minitest run by itself when the
# process exits. Up to multi_test 1.x, MultiTest.disable_autorun (called by cucumber-rails)
# prevented that; since multi_test 2.0 (required by Cucumber 12) it no longer does, so a
# green Cucumber run would end with Minitest parsing Cucumber's own command line and
# exiting with an error on any option it doesn't know (e.g. the '--format' used by the CI).
#
# This restores the previous behaviour: nothing to run, and Cucumber's exit status is kept.
if defined?(Minitest)
  Minitest.singleton_class.prepend(
    Module.new do
      # (Same name and return value as the Minitest.run being overridden)
      def run(*) # rubocop:disable Naming/PredicateMethod
        $ERROR_INFO.is_a?(SystemExit) ? $ERROR_INFO.status.zero? : true
      end
    end
  )
end
