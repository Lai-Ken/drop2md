on run
	display dialog "把一个或多个文件拖到这个图标上。" & return & return & "同目录会生成同名 .md 文件，原文件不会被改动。" buttons {"好"} default button 1 with icon note giving up after 10
end run

on open theFiles
	set converter to "__DROP2MD_HOME__/convert.sh"
	set engine to "__DROP2MD_HOME__/venv/bin/markitdown"
	try
		do shell script "test -x " & quoted form of converter
		do shell script "test -x " & quoted form of engine
	on error
		display dialog "转换环境缺失。" & return & return & "修复方法：在 drop2md 目录里执行 bash install.sh，或双击 repair.command。" buttons {"好"} default button 1 with icon caution giving up after 30
		return
	end try

	-- 页数多的文件要跑很久，先算个大概时间告诉用户，否则会以为卡死
	set heavy to ""
	repeat with f in theFiles
		set p to POSIX path of f
		set n to 0
		try
			set nStr to do shell script "mdls -name kMDItemNumberOfPages -raw " & quoted form of p & " 2>/dev/null | tr -dc 0-9"
			if nStr is not "" then set n to nStr as integer
		end try
		if n >= 60 then
			set heavy to heavy & "· " & (name of (info for f)) & "　" & n & " 页，约 " & (round (n * 4 / 60) rounding up) & " 分钟" & return
		end if
	end repeat
	if heavy is not "" then
		display dialog "以下文件是图片型扫描件，需要逐页识别：" & return & return & heavy & return & "期间不会显示进度，完成后会再弹窗，请勿重复拖动。" buttons {"开始", "取消"} default button 1 with icon note giving up after 30
	end if

	set okCount to 0
	set failCount to 0
	set doneList to ""
	with timeout of 14400 seconds
		repeat with f in theFiles
			set p to POSIX path of f
			try
				do shell script converter & " " & quoted form of p
				set okCount to okCount + 1
				set doneList to doneList & (name of (info for f)) & return
			on error
				set failCount to failCount + 1
			end try
		end repeat
	end timeout

	set msg to "转换完成，成功 " & okCount & " 个"
	if failCount > 0 then
		set msg to msg & "，失败 " & failCount & " 个"
		set msg to msg & return & return & "常见原因：文档加密、页面全是图形或手写。" & return & "详情见 ~/Library/Logs/drop2md.log"
	end if
	try
		display notification msg with title "转Markdown"
	end try
	display dialog msg buttons {"好"} default button 1 with icon note giving up after 20
end open
