-- drop2md - 拖拽入口
-- MIT License, Copyright (c) 2026 Lai-Ken
--
-- 职责只有一件：把文件列表交给进度窗口程序，自己立刻返回。
-- 预检弹窗已去掉，进度显示与结果汇总都由 drop2md-ui 负责，
-- 这样拖进几百页的扫描件时图标不会卡住，也不会出现无法关闭的对话框。

on run
	display dialog "把一个或多个文件拖到这个图标上。" & return & return & "同目录会生成同名 .md 文件，原文件不会被改动。" buttons {"好"} default button 1 with icon note giving up after 8
end run

on open theFiles
	set base to "__DROP2MD_HOME__"
	set helper to base & "/tools/drop2md-ui"
	set converter to base & "/convert.sh"

	try
		do shell script "test -x " & quoted form of helper & " && test -x " & quoted form of converter
	on error
		display dialog "转换环境缺失。" & return & return & "修复方法：在 drop2md 目录里执行 bash install.sh，或双击 repair.command。" buttons {"好"} default button 1 with icon caution giving up after 30
		return
	end try

	set argList to ""
	repeat with f in theFiles
		set argList to argList & " " & quoted form of (POSIX path of f)
	end repeat

	-- nohup 让窗口进程独立于本图标运行，图标随即退出，后续交互不被遮挡
	set logPath to (POSIX path of (path to library folder from user domain)) & "Logs/drop2md.log"
	do shell script "nohup " & quoted form of helper & " " & quoted form of converter & argList & " >> " & quoted form of logPath & " 2>&1 &"
end open
