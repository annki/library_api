# frozen_string_literal: true

Result = Data.define(:success, :data, :errors, :code) do
  def success? = success
  def failure? = !success
end
