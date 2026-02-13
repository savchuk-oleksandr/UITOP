require "rails_helper"

RSpec.describe "Comments", :js, type: :system do
  before do
    Comment.create!(author: "William Shakespeare", content: "Hello Turbo")
    Comment.create!(author: "Another Valid Author", content: "Something else")
  end

  it "disables submit when invalid and enables when valid; updates counter" do
    visit "/comments"

    expect(page).to have_button("Create", disabled: true)

    fill_in "Author", with: "short"
    fill_in "Content", with: "a"
    expect(page).to have_button("Create", disabled: true)

    fill_in "Author", with: "William Shakespeare"
    expect(page).to have_text("1/250")
    expect(page).to have_button("Create", disabled: false)

    execute_script(<<~JS)
      const content = document.querySelector("[data-comment-form-target='content']");
      content.value = "a".repeat(251);
      content.dispatchEvent(new Event("input", { bubbles: true }));
    JS
    expect(page).to have_text("251/250")
    expect(page).to have_button("Create", disabled: true)
  end

  it "creates comment via turbo and resets the form" do
    visit "/comments"

    fill_in "Author", with: "William Shakespeare"
    fill_in "Content", with: "New content"
    click_on "Create"

    expect(page).to have_text("William Shakespeare")
    expect(page).to have_text("New content")

    expect(find_field("Content").value).to eq("")
  end

  it "appends the created comment to the end of the list" do
    visit "/comments"

    author = "Appended Comment Author"
    fill_in "Author", with: author
    fill_in "Content", with: "Created by turbo append"
    click_on "Create"

    within("#comments_list") do
      expect(page).to have_css(".comment-card__author", text: author)
      authors = all(".comment-card__author").map(&:text)
      expect(authors.last).to eq(author)
    end
  end

  it "prevents duplicate records on rapid double submit" do
    visit "/comments"

    author = "Double Submit Author"
    content = "Created once"

    fill_in "Author", with: author
    fill_in "Content", with: content
    expect(page).to have_button("Create", disabled: false)

    execute_script(<<~JS)
      const submit = document.querySelector("[data-comment-form-target='submit']");
      submit.click();
      submit.click();
    JS

    expect(page).to have_text(author)
    expect(Comment.where(author: author, content: content).count).to eq(1)
  end

  it "renders dangerous author/content as plain text (no injected tags)" do
    dangerous_author = "<script>alert('x')</script> Author"
    dangerous_content = "<img src=x onerror=alert(1)> Unsafe"
    Comment.create!(author: dangerous_author, content: dangerous_content)

    visit "/comments"

    within("turbo-frame#comments_results") do
      expect(page).to have_text(dangerous_author)
      expect(page).to have_text(dangerous_content)
      expect(page).to have_no_css("article script")
      expect(page).to have_no_css("article img[onerror]")
    end
  end

  it "keeps filtered results consistent after create with active search" do
    visit "/comments"

    fill_in "Search", with: "shakespeare"
    expect(page).to have_text("William Shakespeare")
    expect(page).not_to have_text("Another Valid Author")

    fill_in "Author", with: "Another Long Author"
    fill_in "Content", with: "Brand new content"
    click_on "Create"

    expect(page).not_to have_text("Another Long Author")
    expect(page).to have_text("William Shakespeare")
  end

  it "appends comment immediately when it matches active filter" do
    visit "/comments"

    fill_in "Search", with: "shakespeare"
    fill_in "Author", with: "Shakespeare The Author"
    fill_in "Content", with: "Matches current query"
    click_on "Create"

    expect(page).to have_text("Shakespeare The Author")
    expect(page).not_to have_text("No results")
  end

  it "disables submit on invalid input" do
    visit "/comments"
    fill_in "Author", with: "short"
    fill_in "Content", with: ""
    expect(page).to have_button("Create", disabled: true)
  end

  it "uses a visually distinct style for disabled and enabled submit states" do
    visit "/comments"
    execute_script(<<~JS)
      const style = document.createElement("style");
      style.setAttribute("data-test-disable-motion", "true");
      style.textContent = "* { transition: none !important; animation: none !important; }";
      document.head.appendChild(style);
    JS

    expect(page).to have_button("Create", disabled: true)

    disabled_styles = evaluate_script(<<~JS)
      (() => {
        const button = document.querySelector("[data-comment-form-target='submit']");
        const styles = window.getComputedStyle(button);
        return {
          cursor: styles.cursor,
          opacity: styles.opacity,
          backgroundColor: styles.backgroundColor,
          borderColor: styles.borderColor
        };
      })();
    JS

    fill_in "Author", with: "William Shakespeare"
    fill_in "Content", with: "Valid content"

    enabled_styles = evaluate_script(<<~JS)
      (() => {
        const button = document.querySelector("[data-comment-form-target='submit']");
        const styles = window.getComputedStyle(button);
        return {
          cursor: styles.cursor,
          opacity: styles.opacity,
          backgroundColor: styles.backgroundColor,
          borderColor: styles.borderColor
        };
      })();
    JS

    differences = disabled_styles.keys.count { |key| disabled_styles[key] != enabled_styles[key] }
    expect(differences).to be >= 1
  end

  it "shows a visible focus outline for keyboard navigation on submit" do
    visit "/comments"

    fill_in "Author", with: "William Shakespeare"
    fill_in "Content", with: "Valid content"

    focus_styles = evaluate_script(<<~JS)
      (() => {
        const button = document.querySelector("[data-comment-form-target='submit']");
        button.focus();
        const styles = window.getComputedStyle(button);
        return { outlineStyle: styles.outlineStyle, outlineWidth: styles.outlineWidth };
      })();
    JS

    expect(focus_styles["outlineStyle"]).to eq("solid")
    expect(focus_styles["outlineWidth"]).not_to eq("0px")
  end

  it "disables create when content contains only spaces" do
    visit "/comments"

    fill_in "Author", with: "William Shakespeare"
    fill_in "Content", with: "   "

    expect(page).to have_button("Create", disabled: true)
  end

  it "live search filters results and toggles empty state" do
    visit "/comments"

    expect(page).to have_text("William Shakespeare")

    fill_in "Search", with: "zzzzzz"
    expect(page).to have_text("No results")

    fill_in "Search", with: "shakespeare"
    expect(page).to have_text("William Shakespeare")
    expect(page).not_to have_text("No results")
  end

  it "shows no results after deleting the last matching comment in filtered view" do
    visit "/comments"

    fill_in "Search", with: "shakespeare"
    expect(page).to have_text("William Shakespeare")
    expect(page).not_to have_text("Another Valid Author")

    within("turbo-frame#comment_#{Comment.find_by!(author: 'William Shakespeare').id}") do
      click_on "Delete"
    end

    expect(page).to have_text("No results")
    expect(page).not_to have_text("William Shakespeare")
  end

  it "shows no results after deleting all comments without active filter" do
    visit "/comments"

    Comment.pluck(:id).each do |comment_id|
      within("turbo-frame#comment_#{comment_id}") do
        click_on "Delete"
      end
    end

    expect(page).to have_text("No results")
  end

  it "shows searching indicator while search request is in-flight" do
    visit "/comments"

    execute_script(<<~JS)
      const originalFetch = window.fetch.bind(window);

      window.fetch = (input, init) => {
        const url = typeof input === "string" ? input : input.url;
        const query = new URL(url, window.location.origin).searchParams.get("q");

        return originalFetch(input, init).then((response) => {
          if (query === "william") {
            return new Promise((resolve) => setTimeout(() => resolve(response), 250));
          }

          return response;
        });
      };
    JS

    fill_in "Search", with: "william"

    expect(page).to have_css("[data-search-target='loading']", visible: true)
    expect(page).to have_no_css("[data-search-target='loading']", visible: true)
  end

  it "debounces search and submits only the last query value" do
    visit "/comments"

    execute_script(<<~JS)
      window.__searchSubmits = [];
      const form = document.querySelector("[data-search-target='form']");
      const input = document.querySelector("[data-search-target='input']");
      const originalRequestSubmit = form.requestSubmit.bind(form);

      form.requestSubmit = function() {
        window.__searchSubmits.push(input.value);
        return originalRequestSubmit();
      };
    JS

    execute_script(<<~JS)
      const input = document.querySelector("[data-search-target='input']");
      ["w", "wi", "wil", "will", "willi", "willia", "william"].forEach((value) => {
        input.value = value;
        input.dispatchEvent(new Event("input", { bubbles: true }));
      });
    JS

    expect(page).to have_text("William Shakespeare")
    expect(page).not_to have_text("Another Valid Author")

    submits = evaluate_script("window.__searchSubmits")
    expect(submits).to eq([ "william" ])
  end

  it "submits only cleared value when search is rapidly typed then erased" do
    visit "/comments"

    execute_script(<<~JS)
      window.__searchSubmits = [];
      const form = document.querySelector("[data-search-target='form']");
      const input = document.querySelector("[data-search-target='input']");
      const originalRequestSubmit = form.requestSubmit.bind(form);

      form.requestSubmit = function() {
        window.__searchSubmits.push(input.value);
        return originalRequestSubmit();
      };
    JS

    execute_script(<<~JS)
      const input = document.querySelector("[data-search-target='input']");
      ["wil", "william", ""].forEach((value) => {
        input.value = value;
        input.dispatchEvent(new Event("input", { bubbles: true }));
      });
    JS

    expect(page).to have_text("William Shakespeare")
    expect(page).to have_text("Another Valid Author")
    expect(page).not_to have_text("No results")

    submits = evaluate_async_script(<<~JS)
      const done = arguments[0];
      const startedAt = Date.now();

      const poll = () => {
        if (window.__searchSubmits.length > 0) {
          done(window.__searchSubmits);
          return;
        }

        if (Date.now() - startedAt > 2500) {
          done(window.__searchSubmits);
          return;
        }

        setTimeout(poll, 25);
      };

      poll();
    JS

    expect(submits).to eq([ "" ])
  end

  it "keeps results for the latest query when slower previous response arrives later" do
    visit "/comments"

    execute_script(<<~JS)
      const originalFetch = window.fetch.bind(window);

      window.fetch = (input, init) => {
        const url = typeof input === "string" ? input : input.url;
        const query = new URL(url, window.location.origin).searchParams.get("q");
        let delay = 0;

        if (query === "william") delay = 700;
        if (query === "another") delay = 50;

        return new Promise((resolve, reject) => {
          originalFetch(input, init)
            .then((response) => setTimeout(() => resolve(response), delay))
            .catch(reject);
        });
      };
    JS

    execute_script(<<~JS)
      window.__searchSubmits = [];
      const form = document.querySelector("[data-search-target='form']");
      const input = document.querySelector("[data-search-target='input']");
      const originalRequestSubmit = form.requestSubmit.bind(form);

      form.requestSubmit = function() {
        window.__searchSubmits.push(input.value);
        return originalRequestSubmit();
      };
    JS

    fill_in "Search", with: "william"
    evaluate_async_script(<<~JS)
      const done = arguments[0];
      const startedAt = Date.now();

      const poll = () => {
        if (window.__searchSubmits.includes("william")) {
          done(true);
          return;
        }

        if (Date.now() - startedAt > 2500) {
          done(false);
          return;
        }

        setTimeout(poll, 25);
      };

      poll();
    JS
    fill_in "Search", with: "another"

    expect(page).to have_text("Another Valid Author")
    expect(page).not_to have_text("William Shakespeare")
  end

  it "keeps single update result on rapid double save in edit form" do
    visit "/comments"

    frame_id = "comment_#{Comment.find_by!(author: 'William Shakespeare').id}"
    updated_content = "Updated once via double save"

    within("turbo-frame##{frame_id}") do
      click_on "Edit"
    end

    within("turbo-frame##{frame_id}") do
      fill_in "Content", with: updated_content

      execute_script(<<~JS)
        const submit = document.querySelector("turbo-frame##{frame_id} [data-comment-form-target='submit']");
        submit.click();
        submit.click();
      JS
    end

    expect(page).to have_text(updated_content)
    expect(Comment.where(content: updated_content).count).to eq(1)
  end

  it "returns to comment card when edit is canceled" do
    visit "/comments"

    frame_id = "comment_#{Comment.find_by!(author: 'William Shakespeare').id}"

    within("turbo-frame##{frame_id}") do
      click_on "Edit"
    end

    within("turbo-frame##{frame_id}") do
      expect(page).to have_text("Edit Comment")
      click_on "Cancel"
    end

    within("turbo-frame##{frame_id}") do
      expect(page).to have_text("William Shakespeare")
      expect(page).to have_button("Delete")
      expect(page).to have_link("Edit")
    end
  end

  it "does not show no-results while a single filtered comment is being edited" do
    visit "/comments"

    fill_in "Search", with: "shakespeare"
    frame_id = "comment_#{Comment.find_by!(author: 'William Shakespeare').id}"
    expect(page).to have_css("[data-search-current-query='shakespeare']")
    expect(page).to have_no_css("[data-search-target='loading']", visible: true)
    expect(page).to have_css("turbo-frame##{frame_id}")

    within("turbo-frame##{frame_id}") do
      click_on "Edit"
    end

    expect(page).not_to have_text("No results")
    within("turbo-frame##{frame_id}") do
      expect(page).to have_text("Edit Comment")
    end
  end

  it "disables save on invalid edit data and enables it on valid data" do
    visit "/comments"

    frame_id = first("turbo-frame[id^='comment_']")[:id]

    within("turbo-frame##{frame_id}") do
      click_on "Edit"
    end

    within("turbo-frame##{frame_id}") do
      initial_content = find_field("Content").value.to_s
      initial_length = initial_content.length

      expect(page).to have_button("Save", disabled: false)
      expect(page).to have_text("#{initial_length}/250")

      fill_in "Author", with: "short"
      expect(page).to have_button("Save", disabled: true)

      fill_in "Content", with: "   "
      expect(page).to have_button("Save", disabled: true)

      fill_in "Content", with: "Edited content"
      expect(page).to have_text("14/250")

      fill_in "Author", with: "William Shakespeare"
      expect(page).to have_button("Save", disabled: false)
    end
  end

  it "removes updated comment from filtered results when it no longer matches query" do
    visit "/comments"

    fill_in "Search", with: "shakespeare"
    frame_id = "comment_#{Comment.find_by!(author: 'William Shakespeare').id}"
    expect(page).to have_css("[data-search-current-query='shakespeare']")
    expect(page).to have_no_css("[data-search-target='loading']", visible: true)
    expect(page).to have_css("turbo-frame##{frame_id}")

    within("turbo-frame##{frame_id}") do
      click_on "Edit"
    end

    within("turbo-frame##{frame_id}") do
      expect(page).to have_text("Edit Comment")
      fill_in "Author", with: "Completely Different"
      click_on "Save"
    end

    expect(page).to have_text("No results")
    expect(page).not_to have_text("William Shakespeare")
  end
end
