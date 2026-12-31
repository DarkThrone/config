# Voice examples

All of these are invented to show the register.

## Chat

Do:

> Hey <@Sam> can you have a look, the site builds on my machine but the preview is still showing last week's page

Don't:

> Hi Sam — hope you're well. I wanted to flag a potential discrepancy between my local build and the current preview environment, which appears to be out of date. Would you be able to take a look when you have a moment?

Do:

> Don't do it by hand, I've got a script for that

Do:

> It's a small one, wanna grab it? I'll send you the issue

Do, standup:

> Y:
> • Fixed the login redirect
> • Moved two parsers to the new API
> T:
> • Finish the settings page
> • Merge the installer

Don't (same standup, LLM):

> What did you do yesterday?
> I made strong progress across several workstreams, including resolving an authentication issue and advancing our API migration.

## Writeup

Do, opener:

> :mag: Had a look. The backup job has been failing since Monday, and nobody got told. Fixing it now.
>
> Impact: no backups for three days. Nothing is lost, the originals are all there.

Do, correction:

> Went through it again. Most of it holds, one part doesn't.
>
> Confirmed: the disk filled up and the job stopped.
>
> Correction on "the update caused it": the first failure is a day older than the update.

Don't:

> ## Summary
> After a comprehensive investigation, I wanted to share some key takeaways. The failures may be indicative of an underlying issue, and it might make sense to consider further action if things don't improve.

## Durable

Do (PR Problem):

> `parseConfig` hard-codes `~/.config` as the only location, so anyone with `XDG_CONFIG_HOME` set gets the defaults and no error.

Don't:

> This PR introduces a more robust and comprehensive approach to config resolution, unlocking greater flexibility for our users.
