class_name Words
extends RefCounted
## Small pieces of wording used in several places.

## "1 day" or "5 days".
static func days(n: int) -> String:
	return "1 day" if n == 1 else "%d days" % n
