# Task Brief Template

The page has a header and four sections, always in this order. The whole page stays under 900 words.

| Part | Content | Word budget |
|------|---------|-------------|
| Header | Title, one sentence on what the task is, read time | 40 |
| Before you start | 2 to 4 background ideas, one or two sentences each | 250 |
| The task | What has to be done and what the issue is. Open questions, if any, as a short list at the end | 150 |
| Why it matters | What goes wrong if it is left alone, for whom, how often | 120 |
| Ways to solve it | 2 or 3 options with how, good, bad, effort. One marked as the suggested start | 340 |

## Page Layout

- One column, readable width, large body text
- Each background idea as a small card with the term in bold
- Options as a table or side by side cards: Option, How it works, Good, Bad, Effort (S, M, L)
- The suggested option gets a visible "Suggested start" label
- A diagram only when it explains faster than a sentence, for example a flow of three or four boxes

## Example

```
# Move image uploads off the web server
Uploads are saved on the web server's disk, and we need them somewhere shared. 3 min read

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
