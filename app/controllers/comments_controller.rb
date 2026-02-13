class CommentsController < ApplicationController
  before_action :set_comment, only: %i[show edit update destroy]

  def index
    @comment = Comment.new
    @query = params[:q].to_s.strip
    @comments = Comment.oldest_first.search(@query)

    if turbo_frame_request?
      render partial: "comments/results_frame", locals: { comments: @comments, query: @query }
    end
  end

  def create
    @comment = Comment.new(comment_params)
    @query = params[:q].to_s.strip

    respond_to do |format|
      if @comment.save
        @append_comment = Comment.search(@query).where(id: @comment.id).exists?
        format.turbo_stream
        format.html { redirect_to comments_path(q: @query.presence), notice: "Created", status: :see_other }
      else
        format.turbo_stream { render :create_error, status: :unprocessable_entity }
        format.html do
          @comments = Comment.oldest_first.search(@query)
          render :index, status: :unprocessable_entity
        end
      end
    end
  end

  def show
    return handle_missing_comment if @comment.blank?
    redirect_to comments_path(q: params[:q]) unless turbo_frame_request?
  end

  def edit
    return handle_missing_comment if @comment.blank?
    redirect_to comments_path(q: params[:q]) unless turbo_frame_request?
  end

  def update
    return handle_missing_comment if @comment.blank?

    @query = params[:q].to_s.strip

    respond_to do |format|
      if @comment.update(comment_params)
        @keep_comment_in_results = Comment.search(@query).where(id: @comment.id).exists?
        format.turbo_stream
        format.html { redirect_to comments_path(q: @query.presence), notice: "Updated", status: :see_other }
      else
        format.turbo_stream { render :update_error, status: :unprocessable_entity }
        format.html { render :edit, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    return handle_missing_comment if @comment.blank?

    @query = params[:q].to_s.strip
    @comment.destroy

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to comments_path(q: @query.presence), notice: "Deleted", status: :see_other }
    end
  end

  private

  def set_comment
    @comment = Comment.find_by(id: params[:id])
  end

  def comment_params
    params.require(:comment).permit(:author, :content)
  end

  def handle_missing_comment
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.remove(comment_dom_id), status: :not_found
      end
      format.html do
        if turbo_frame_request?
          render partial: "comments/missing", locals: { dom_id: comment_dom_id }, status: :not_found
        else
          redirect_to comments_path, alert: "Comment not found"
        end
      end
    end
  end

  def comment_dom_id
    ActionView::RecordIdentifier.dom_id(Comment.new(id: params[:id]))
  end
end
