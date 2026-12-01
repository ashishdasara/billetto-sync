module ApplicationHelper
  def display_time(event)
    if event.starts_at.present?
      content_tag(:div) do
        concat(content_tag(:i, "", class: "fa fa-clock-o"))
        concat(" ")
        concat(time_tag(event.starts_at, format: "%B %-d, %Y at %H:%M %Z"))
      end
    else
      content_tag(:div, "Date unavailable")
    end
  end

  def vote_history_description(event)
    previous_direction = event.data.with_indifferent_access[:previous_direction]

    case event
    when EventUpvoted
      previous_direction ? "Changed from Dislike to Like" : "Liked"
    when EventDownvoted
      previous_direction ? "Changed from Like to Dislike" : "Disliked"
    when EventVoteRemoved
      "Removed a #{previous_direction == "up" ? "like" : "dislike"} vote"
    else
      "Vote activity recorded"
    end
  end
end
