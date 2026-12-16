# README

## Development

Configure PostgreSQL in `config/database.yml`, using
`config/database.yml.example` as a starting point, then run:

```sh
bundle install #install gems
bin/rails db:prepare # create db
bin/dev # run server, css, and solidqueue
```

Note: We are using separate databases for server data, solidqueue, solidcache and solidcable.

### Clerk authentication

Create a [Clerk application](https://dashboard.clerk.com/) and configure its
sign-in methods. Add both keys from its API keys page to Rails encrypted
credentials with `bin/rails credentials:edit`:

```yaml
clerk:
  publishable_key: pk_test_...
  secret_key: sk_test_...
```

Default configuration has already been added but may be removed soon.

Events can be loaded from Billetto into events table by running:

```sh
rake billetto:sync
```

Data gets synced with Billetto everyday at 12:00 AM.

Mission Control at `/jobs` requires HTTP Basic authentication. Configure its
credentials for the current environment with:

```sh
bin/rails mission_control:jobs:authentication:configure
```

The command prompts for a username, generates a password, and stores both in
encrypted Rails credentials. Restart the server after configuring them.

The event list is available at `/` (root) and `/events`, with 20 events per page and
numbered navigation. Navigation uses a count query to determine the total pages.

### Voting

Authenticated Users upvote or downvote Events which enter through `VotesController`, which sends a
`Voting::RecordEventVote` command to the command bus. The bus runs
`Voting::Service` in a transaction.
Clicking the current direction removes a vote, choosing the other direction switches it.
Each change publishes a validated fact to the event's stream, and the subscriber registered in
`Voting.subscriptions` synchronously updates the vote-count read model.
The existing top-level fact names are retained so stored history remains readable.

`Voting.subscriptions` also registers `Voting::SendUpvoteEmail`, an async Active Job
handler for `EventUpvoted`. `Voting::SendUpvoteEmail` finds the voter's primary email using the configured
Clerk SDK and delivers the notification inside the job, passing the event ID
positionally to the mailer.
