# frozen_string_literal: true

# Tags SQL issued inside a Sidekiq job for PlanetScale Insights.
# Blank values are omitted from the SQLCommenter comment, so web requests
# stay free of job and queue tags.
class SidekiqQueryTags
  def call(_worker, job, queue)
    self.class.wrap(job: job["class"], queue: job["queue"] || queue) { yield }
  end

  def self.wrap(job:, queue:)
    ActiveSupport::ExecutionContext.set(
      sidekiq_job: job.to_s,
      sidekiq_queue: queue.to_s
    ) { yield }
  end

  def self.job
    ActiveSupport::ExecutionContext.to_h[:sidekiq_job].presence
  end

  def self.queue
    ActiveSupport::ExecutionContext.to_h[:sidekiq_queue].presence
  end
end
