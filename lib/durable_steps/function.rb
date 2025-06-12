require "ostruct"

module DurableSteps
  module Function
    extend ActiveSupport::Concern

    included do
      class_attribute :_function_id, default: nil
      class_attribute :_triggers, default: {}
      class_attribute :_concurrency_options, default: {}
      class_attribute :_throttle_options, default: {}
      class_attribute :_steps, default: []
    end

    class_methods do
      # Public: Set a stable identifier for this function.
      def id(value = nil)
        return _function_id unless value
        self._function_id = value.to_s
      end

      # Public: Configure event trigger routing.
      def triggers(**opts)
        self._triggers = opts
      end

      # Public: Configure concurrency keys + limits.
      def concurrency(**opts)
        self._concurrency_options = opts
      end

      # Public: Configure throttle / rate-limit rules.
      def throttle(**opts)
        self._throttle_options = opts
      end

      # Public: Declare an executable step. The block will run when the function executes.
      def step(name, &blk)
        raise ArgumentError, "step requires a block" unless blk

        wrapped = proc do |ctx|
          ctx.memoize(name) do
            instance_exec(ctx, &blk)
          end
        end

        self._steps += [ { name: name.to_s, block: wrapped } ]
      end

      # Utility: Run all steps immediately. This is *only* for development demos until
      # the actual runtime (RunFunctionJob + continuations) is implemented.
      def run(event_payload = {})
        new.__execute_inline(event_payload)
      end
    end

    # Internal: naive inline runner used by demo rake task.
    def __execute_inline(event)
      ctx = DurableSteps::Context.new(event:, run_id: SecureRandom.uuid)
      self.class._steps.each do |step|
        instance_exec(ctx, &step[:block])
      end
    end
  end
end
