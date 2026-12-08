require "active_support"

module Lookbook
  class Reloaders
    attr_reader :reloaders

    def initialize
      @reloaders = []
    end

    def add(name, directories, extensions, &callback)
      reloader = Reloader.new(name, directories, extensions, &callback)
      reloaders.push(reloader)

      if Engine.reloading?
        Rails.application.reloaders << reloader
        Rails.application.reloader.to_run { reloader.execute_if_updated }
      end

      reloader
    end

    def execute(name = nil)
      reloaders.each do |reloader|
        reloader.execute if name.nil? || name == reloader.name
      end
    end

    def register_changes(changes)
      reloader = reloaders.find { |reloader| reloader.watching?(changes) }
      reloader&.add_changes(changes)
    end

    class Reloader
      CHANGE_TYPES = [:modified, :added, :removed].freeze

      delegate :execute, :execute_if_updated, :updated?, to: :file_watcher

      attr_reader :name, :directories, :extensions, :callback
      attr_accessor :last_changes

      def initialize(name, directories, extensions, &callback)
        @name = name.to_sym
        @directories = directories
        @extensions = extensions
        @callback = callback
        @last_changes = nil
        @changes_mutex = Mutex.new
      end

      # Merges a batch of changes into the ones not reloaded yet, so that
      # every batch received between two reloads gets applied. Each path
      # keeps its latest change, except that a path added or modified after
      # an earlier change is reported as modified.
      def add_changes(changes)
        @changes_mutex.synchronize do
          @last_changes = merge_changes(@last_changes, changes)
        end
      end

      def watching?(changes)
        file_paths = changes.to_h.values.flatten
        !!file_paths.find do |file_path|
          file_path = Pathname(file_path).expand_path
          directories.find do |dir_path|
            matcher = File.expand_path(File.join(dir_path, "**"))
            file_path.fnmatch?(matcher)
          end
        end
      end

      protected

      def file_watcher
        return @_file_watcher if @_file_watcher

        to_watch = directories.each_with_object({}) do |directory, result|
          result[directory] = extensions
        end

        @_file_watcher ||= FileWatcher.new([], to_watch) do
          changes = @changes_mutex.synchronize do
            @last_changes.tap { @last_changes = nil }
          end
          callback.call(changes)
        end
      end

      def merge_changes(*batches)
        changes_by_path = {}
        batches.compact.each do |batch|
          CHANGE_TYPES.each do |type|
            Array(batch[type]).each do |path|
              path = path.to_s
              changes_by_path[path] = (changes_by_path.key?(path) && type != :removed) ? :modified : type
            end
          end
        end
        return if changes_by_path.empty?

        CHANGE_TYPES.to_h do |type|
          [type, changes_by_path.filter_map { |path, path_type| path if path_type == type }]
        end
      end
    end
  end
end
