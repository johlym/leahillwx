# frozen_string_literal: true

require "test_helper"

class SidekiqQueryTagsTest < ActiveSupport::TestCase
  test "middleware exposes the job class and queue only while the job runs" do
    payload = { "class" => "GenerateAllTimeRecordsJob", "queue" => "default" }
    seen = nil

    SidekiqQueryTags.new.call(nil, payload, "default") do
      seen = [ SidekiqQueryTags.job, SidekiqQueryTags.queue ]
    end

    assert_equal [ "GenerateAllTimeRecordsJob", "default" ], seen
    assert_nil SidekiqQueryTags.job
    assert_nil SidekiqQueryTags.queue
  end

  test "blank context omits both tags" do
    assert_nil SidekiqQueryTags.job
    assert_nil SidekiqQueryTags.queue
  end
end
