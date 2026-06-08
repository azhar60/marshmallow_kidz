class ApplicationPolicy
  attr_reader :user, :record

  def initialize(user, record)
    @user = user
    @record = record
  end

  # Role helpers — check WHO, never WHAT or WHEN

  def owner?
    user&.owner? || false
  end

  # Explicitly checks the two known roles rather than "any authenticated user",
  # so introducing a future role does not silently widen access to shared sections.
  def owner_or_sales?
    user&.owner? || user&.sales? || false
  end

  # Default action predicates — deny by default; concrete policies override

  def index?
    false
  end

  def show?
    false
  end

  def new?
    false
  end

  def create?
    false
  end

  def edit?
    false
  end

  def update?
    false
  end

  def destroy?
    false
  end

  class Scope
    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      raise NotImplementedError, "#{self.class} must implement #resolve"
    end

    private

    attr_reader :user, :scope
  end
end
