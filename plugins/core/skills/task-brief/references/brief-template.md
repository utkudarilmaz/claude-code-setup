# Task Brief Template

The page has a header and four sections, always in this order. A task that is already In progress or Done gets a fifth section, "Where it stands". The whole page stays under 900 words either way, so a started task uses the smaller budgets.

| Part | Content | Not started | In progress or Done |
|------|---------|-------------|---------------------|
| Header | Title, one sentence on what the task is, status, read time | 40 | 40 |
| Before you start | 2 to 4 background ideas, one or two sentences each | 250 | 170 |
| The task | What has to be done and what the issue is. Open questions, if any, as a short list at the end | 150 | 110 |
| Why it matters | What goes wrong if it is left alone, for whom, how often | 120 | 90 |
| Ways to solve it | 2 or 3 options with how, good, bad, effort. One marked as the suggested start, or as "Chosen" for a started task | 340 | 190 |
| Where it stands | Only for a started task: chosen solution, why this one, what happened, what is left or the result | 0 | 300 |

## Where It Stands

Four short parts, in this order:

| Part | Content |
|------|---------|
| Chosen solution | What was built and how it works, in two or three sentences, from the actual code |
| Why this one | The recorded reason, with a link to where it was recorded. "No reason was recorded" when there is none; an inferred reason is labeled as inference |
| What happened | 3 to 6 dated steps with links: pull requests, reviews that changed the approach, problems hit, deploys |
| What is left / Result | In progress: open work, blockers, next step. Done: what changed for users, checked in the source, and any follow-up |

## Page Layout

- One column, readable width, large body text
- Each background idea as a small card with the term in bold
- Options as a table or side by side cards: Option, How it works, Good, Bad, Effort (S, M, L)
- The suggested option gets a visible "Suggested start" label, or "Chosen" for a started task
- The status shows in the header as a label: Not started, In progress, or Done
- "What happened" as a short timeline
- A diagram only when it explains faster than a sentence, for example a flow of three or four boxes

## Example

```
# Move image uploads off the web server
Uploads are saved on the web server's disk, and we need them somewhere shared. Not started. 3 min read

## Before you start
**Web server**: the program that answers browser requests. We run three copies of it.
**Load balancer**: the part that sends each request to one of the three copies, like a host seating guests at different tables.
**Object storage**: a service that keeps files and serves them by name, such as S3.

## The task
When a user uploads a profile photo, the copy of the web server that got the request saves it to its own disk.
The other two copies cannot see that file. The task is to save uploads in one place that every copy can read.
Open questions:
- Do old uploads need to move too, or only new ones?

## Why it matters
Two out of three times the photo shows as broken after upload, because the next request lands on another copy.
Support gets about 15 tickets a week about it.

## Ways to solve it
| Option | How it works | Good | Bad | Effort |
|---|---|---|---|---|
| Object storage (suggested start) | Save uploads to S3 and store the file name | Every copy sees every file; scales | New service to set up | M |
| Shared disk | Mount one network disk on all three copies | No code change in upload logic | One disk becomes a single point of failure | S |
| Sticky sessions | The load balancer sends a user to the same copy every time | Quick config change | Hides the problem; breaks when a copy restarts | S |

Suggested start: object storage, because it fixes the cause and the other two only move it.
```

## Example: Where It Stands

The same task, a week later, In progress:

```
## Where it stands
Chosen solution: uploads now go to S3. The upload handler saves the file there and stores
only its name in the database; pages build the photo link from that name.

Why this one: the pull request says sticky sessions broke on every deploy, and a shared disk
would make one disk a single point of failure (PR #311).

What happened:
- Mar 3: PR #311 opened with S3 uploads
- Mar 4: review asked to keep old photos working; a fallback to the local disk was added
- Mar 6: merged and deployed; broken photo tickets dropped from 15 to 2 that week

What is left: move the old photos to S3 and remove the fallback (open question above).
```
