require "rails_helper"
require "cgi"

RSpec.describe "Comments", type: :request do
  def turbo_stream_headers
    { "ACCEPT" => "text/vnd.turbo-stream.html" }
  end

  describe "POST /comments" do
    let(:valid_params) do
      { comment: { author: "Some Valid Autor", content: "Hello Turbo" } }
    end

    let(:invalid_params) do
      { comment: { author: "short", content: "" } }
    end

    it "returns 200 on success" do
      post comments_path, params: valid_params, headers: turbo_stream_headers
      expect(response).to have_http_status(:ok)
    end

    it "returns turbo stream media type on success" do
      post comments_path, params: valid_params, headers: turbo_stream_headers
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    end

    it "includes append turbo-stream action on success" do
      post comments_path, params: valid_params, headers: turbo_stream_headers
      expect(response.body).to include('turbo-stream action="append"')
    end

    it "targets comments_list on success" do
      post comments_path, params: valid_params, headers: turbo_stream_headers
      expect(response.body).to include('target="comments_list"')
    end

    it "updates new_comment frame on success" do
      post comments_path, params: valid_params, headers: turbo_stream_headers
      expect(response.body).to include('target="new_comment"')
    end

    it "returns 422 on failure" do
      post comments_path, params: invalid_params, headers: turbo_stream_headers
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "re-renders form into new_comment frame on failure" do
      post comments_path, params: invalid_params, headers: turbo_stream_headers
      expect(response.body).to include('target="new_comment"')
    end

    it "does not append comment when active query does not match new comment" do
      post comments_path,
           params: { q: "shakespeare", comment: { author: "Another Valid Autor", content: "Other" } },
           headers: turbo_stream_headers

      expect(response.body).not_to include('target="comments_list"')
      expect(response.body).to include('target="new_comment"')
    end

    it "appends comment when active query matches new comment" do
      post comments_path,
           params: { q: "shakespeare", comment: { author: "William Shakespeare", content: "New" } },
           headers: turbo_stream_headers

      expect(response.body).to include('turbo-stream action="append"')
      expect(response.body).to include('target="comments_list"')
    end

    it "preserves query in html redirect on success" do
      post comments_path,
           params: { q: "shakespeare", comment: { author: "William Shakespeare", content: "New" } }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(comments_path(q: "shakespeare"))
    end
  end

  describe "PATCH /comments/:id" do
    let!(:comment) { Comment.create!(author: "Some Valid Autor", content: "Old") }

    it "returns 200 on success" do
      patch comment_path(comment),
            params: { comment: { content: "New" } },
            headers: turbo_stream_headers
      expect(response).to have_http_status(:ok)
    end

    it "replaces dom_id target on success" do
      patch comment_path(comment),
            params: { comment: { content: "New" } },
            headers: turbo_stream_headers

      target = ActionView::RecordIdentifier.dom_id(comment)
      expect(response.body).to include(%(turbo-stream action="replace" target="#{target}"))
    end

    it "returns 422 on validation error" do
      patch comment_path(comment),
            params: { comment: { author: "short" } },
            headers: turbo_stream_headers
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "replaces dom_id target on validation error" do
      patch comment_path(comment),
            params: { comment: { author: "short" } },
            headers: turbo_stream_headers

      target = ActionView::RecordIdentifier.dom_id(comment)
      expect(response.body).to include(%(turbo-stream action="replace" target="#{target}"))
    end

    it "renders edit form with validation errors on turbo validation error" do
      patch comment_path(comment),
            params: { comment: { author: "short" } },
            headers: turbo_stream_headers

      expect(response.body).to include("Edit Comment")
      expect(response.body).to include(%(name="comment[author]"))
      expect(response.body).to include(%(value="Save"))
      expect(response.body).to include(%(action="#{comment_path(comment)}"))
      expect(response.body).to include("is too short")
    end

    it "returns 422 for content with only spaces and renders validation error" do
      patch comment_path(comment),
            params: { comment: { content: "   " } },
            headers: turbo_stream_headers

      expect(response).to have_http_status(:unprocessable_content)
      expect(CGI.unescapeHTML(response.body)).to include("Content can't be blank")
    end

    it "removes comment from filtered results when updated comment no longer matches query" do
      comment.update!(author: "William Shakespeare")

      patch comment_path(comment),
            params: { q: "shakespeare", comment: { author: "Completely Different" } },
            headers: turbo_stream_headers

      target = ActionView::RecordIdentifier.dom_id(comment)
      expect(response.body).to include(%(turbo-stream action="remove" target="#{target}"))
    end

    it "keeps comment in filtered results when updated comment still matches query" do
      comment.update!(author: "William Shakespeare")

      patch comment_path(comment),
            params: { q: "shakespeare", comment: { content: "Still matching" } },
            headers: turbo_stream_headers

      target = ActionView::RecordIdentifier.dom_id(comment)
      expect(response.body).to include(%(turbo-stream action="replace" target="#{target}"))
    end

    it "preserves query in html redirect on success" do
      patch comment_path(comment), params: { q: "shakespeare", comment: { content: "New" } }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(comments_path(q: "shakespeare"))
    end
  end

  describe "DELETE /comments/:id" do
    let!(:comment) { Comment.create!(author: "Some Valid Autor", content: "To be removed") }

    it "returns 200" do
      delete comment_path(comment), headers: turbo_stream_headers
      expect(response).to have_http_status(:ok)
    end

    it "removes dom_id target" do
      delete comment_path(comment), headers: turbo_stream_headers

      target = ActionView::RecordIdentifier.dom_id(comment)
      expect(response.body).to include(%(turbo-stream action="remove" target="#{target}"))
    end

    it "returns not found turbo stream for missing record instead of raising" do
      delete comment_path("999999"), headers: turbo_stream_headers

      target = ActionView::RecordIdentifier.dom_id(Comment.new(id: 999999))
      expect(response).to have_http_status(:not_found)
      expect(response.body).to include(%(turbo-stream action="remove" target="#{target}"))
    end

    it "preserves query in html redirect on success" do
      delete comment_path(comment), params: { q: "shakespeare" }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(comments_path(q: "shakespeare"))
    end
  end

  describe "GET /comments?q=" do
    before do
      Comment.create!(author: "William Shakespeare", content: "Hello Turbo")
      Comment.create!(author: "Another Valid Author", content: "Other")
    end

    it "finds by author case-insensitively" do
      get comments_path, params: { q: "WILLIAM" }
      expect(response.body).to include("William Shakespeare")
    end

    it "filters out non-matching authors" do
      get comments_path, params: { q: "WILLIAM" }
      expect(response.body).not_to include("Another Valid Author")
    end

    it "finds by content case-insensitively" do
      get comments_path, params: { q: "hello" }
      expect(response.body).to include("Hello Turbo")
    end

    it "escapes author and content in HTML output" do
      dangerous_author = "<script>alert('x')</script>Author"
      dangerous_content = "<img src=x onerror=alert(1)>"
      Comment.create!(author: dangerous_author, content: dangerous_content)

      get comments_path

      expect(response.body).to include(CGI.escapeHTML(dangerous_author))
      expect(response.body).to include(CGI.escapeHTML(dangerous_content))
    end

    it "renders native HTML constraints for author and content fields" do
      get comments_path

      expect(response.body).to include('name="comment[author]"')
      expect(response.body).to include('minlength="15"')
      expect(response.body).to include('name="comment[content]"')
      expect(response.body).to include('maxlength="250"')
    end

    it "renders only results frame for turbo-frame search request" do
      get comments_path, params: { q: "WILLIAM" }, headers: { "Turbo-Frame" => "comments_results" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('turbo-frame id="comments_results"')
      expect(response.body).not_to include('class="comments-page"')
    end
  end

  describe "GET /comments/:id and /comments/:id/edit" do
    let!(:comment) { Comment.create!(author: "Some Valid Author", content: "Body") }

    it "redirects top-level show request to index" do
      get comment_path(comment), params: { q: "body" }

      expect(response).to redirect_to(comments_path(q: "body"))
    end

    it "redirects top-level edit request to index" do
      get edit_comment_path(comment), params: { q: "body" }

      expect(response).to redirect_to(comments_path(q: "body"))
    end

    it "renders comment frame for turbo-frame show request" do
      get comment_path(comment), headers: { "Turbo-Frame" => ActionView::RecordIdentifier.dom_id(comment) }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(ActionView::RecordIdentifier.dom_id(comment))
    end

    it "renders edit frame for turbo-frame edit request" do
      get edit_comment_path(comment), headers: { "Turbo-Frame" => ActionView::RecordIdentifier.dom_id(comment) }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Edit Comment")
    end
  end
end
