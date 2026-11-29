-- TailBridge - tiny helper app that shows notifications with the TailBridge icon.
-- Reads the title (line 1) and text (line 2) from /tmp/tailbridge-<uid>/notify
on run
	try
		set uid to do shell script "id -u"
		set f to "/tmp/tailbridge-" & uid & "/notify"
		set raw to do shell script "cat " & quoted form of f & " 2>/dev/null; rm -f " & quoted form of f
		set lns to paragraphs of raw
		set t to "TailBridge"
		set b to ""
		if (count of lns) > 0 then set t to item 1 of lns
		if (count of lns) > 1 then set b to item 2 of lns
		display notification b with title t
		delay 1
	end try
	quit
end run
