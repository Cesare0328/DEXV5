-- < Fix for module threads not being supported since synapse x > --
local script = getgenv().Dex:WaitForChild("ScriptEditor"):WaitForChild("ScriptEditor")
-- < Aliases > --
local Vector2_zero = Vector2.zero
local Vector2_new = Vector2.new
local Color3_fromRGB = Color3.fromRGB
local Color3_new = Color3.new
local table_insert = table.insert
local table_remove = table.remove
local table_concat = table.concat
local table_clear = table.clear
local min, max, floor, ceil, random = math.min, math.max, math.floor, math.ceil, math.random
local sub, gsub, match, gmatch, find, rep, format, lower = string.sub, string.gsub, string.match, string.gmatch, string.find, string.rep, string.format, string.lower
local udim2 = UDim2.new
local newInst = Instance.new
local wait = task.wait
-- < Services > --
local UserInputService = cloneref(game:GetService("UserInputService"))
local InsertService = cloneref(game:GetService("InsertService"))
local TweenService = cloneref(game:GetService("TweenService"))
local TextService = cloneref(game:GetService("TextService"))
local RunService = cloneref(game:GetService("RunService"))
local Players = cloneref(game:GetService("Players"))
-- < Class Aliases > --
local IsA = Players.IsA
local WaitForChild = Players.WaitForChild
local FindFirstChild = Players.FindFirstChild
local GetPropertyChangedSignal = Players.GetPropertyChangedSignal
local ClearAllChildren = Players.ClearAllChildren
local FindFirstChildOfClass = Players.FindFirstChildOfClass
local IsMouseButtonPressed = UserInputService.IsMouseButtonPressed
local GetFocusedTextBox = UserInputService.GetFocusedTextBox
local GetTextSize = TextService.GetTextSize
local LoadLocalAsset = InsertService.LoadLocalAsset
local Connect, Wait = (function()
	local A = Players.Changed
	return A.Connect, A.Wait
end)()
-- < Bindables > --
local Bindables = WaitForChild(script.Parent.Parent, "Bindables", 300)
local OpenScript_Bindable = WaitForChild(Bindables, "OpenScript", 300)
-- < Upvalues > --
local cache, dragger, CurrentScript = {}, {}, nil
local editor = script.Parent
local TopBar = WaitForChild(editor, "TopBar")
local OtherFrame = WaitForChild(TopBar, "Other")
local SaveScript = WaitForChild(OtherFrame, 'SaveScript')
local CopyScript = WaitForChild(OtherFrame, 'CopyScript')
local ClearScript = WaitForChild(OtherFrame, 'ClearScript')
local DebugScript = WaitForChild(OtherFrame, 'DebugScript')
local FileName = WaitForChild(OtherFrame, 'FileName')
local CloseEditor = WaitForChild(TopBar, "Close")
local Title	= WaitForChild(TopBar, "Title")
local LocalPlayer = Players.LocalPlayer
local PlayerMouse = LocalPlayer:GetMouse()
local Heartbeat = RunService.Heartbeat
local MinSize = editor.Editor.Size
local ResizeEdgeSize = 0.1
local IsResizing = false
local ResizeDirection = ""
local StartMousePos = Vector2.new(0, 0)
local StartFrameSize = UDim2.new(0, 0, 0, 0)
local StartFramePos = UDim2.new(0, 0, 0, 0)
local StartEditorSize = UDim2.new(0, 0, 0, 0)

-- < Source > --
do
	function dragger.new(frame)
		frame.Draggable = false
		local s, event = pcall(function()
			return frame.MouseEnter
		end)
		if s then
			frame.Active = true
			Connect(event, function()
				local input = Connect(frame.InputBegan, function(key)
					if key.UserInputType == Enum.UserInputType.MouseButton1 then
						local objectPosition = Vector2_new(PlayerMouse.X - frame.AbsolutePosition.X, PlayerMouse.Y - frame.AbsolutePosition.Y)
						while IsMouseButtonPressed(UserInputService, Enum.UserInputType.MouseButton1) do
							task.wait(0)
							pcall(function()
								frame:TweenPosition(udim2(0, PlayerMouse.X - objectPosition.X + (frame.Size.X.Offset * frame.AnchorPoint.X), 0, PlayerMouse.Y - objectPosition.Y + (frame.Size.Y.Offset * frame.AnchorPoint.Y)), 'Out', 'Quad', .1, true)
							end)
						end
					end
				end)
				local leave
				leave = Connect(frame.MouseLeave, function()
					input:Disconnect()
					leave:Disconnect()
					input = nil
					leave = nil
				end)
			end)
		end
	end
end

dragger.new(editor)

local newline, tab = "\n", "\t"
local TabText = rep(" ", 4)
local function Split(str, del)
    if del == "" then
        local result = table.create(#str)
        for i = 1, #str do result[i] = sub(str, i, i) end
        return result
    end
    return string.split(str, del)
end

local Place = {
	new = function(X, Y)
		return {X = X, Y = Y}
	end
}

local Lexer do
local builtinBuckets = {}
local function addBuiltin(name)
    local first = sub(name, 1, 1)
    local bucket = builtinBuckets[first]
    if not bucket then
        bucket = {}
        builtinBuckets[first] = bucket
    end
    bucket[#bucket + 1] = name
end
for key, value in next, getrenv() do
    if typeof(key) == "string" and #key > 0 then
        addBuiltin(key)
        if typeof(value) == "table" then
            for member in next, value do
                if typeof(member) == "string" then addBuiltin(key .. "." .. member) end
            end
        end
    end
end
for _, bucket in pairs(builtinBuckets) do
    table.sort(bucket, function(a, b) return #a > #b end)
end
	local Keywords = {
		["and"] = true,
		["break"] = true,
		["do"] = true,
		["else"] = true,
		["elseif"] = true,
		["end"] = true,
		["false"] = true,
		["for"] = true,
		["function"] = true,
		["if"] = true,
		["in"] = true,
		["local"] = true,
		["nil"] = true,
		["not"] = true,
		["true"] = true,
		["or"] = true,
		["repeat"] = true,
		["continue"] = true,
		["return"] = true,
		["then"] = true,
		["until"] = true,
		["while"] = true,
		["self"] = true
	}
	local Tokens = {
		Comment = 1,
		Keyword = 2,
		Number = 3,
		Operator = 4,
		String = 5,
		Identifier = 6,
		Builtin = 7,
		Symbol = 19400
	}
for name, id in pairs(table.clone(Tokens)) do Tokens[id] = name end
local Stream
	do
		function Stream(Input, FileName)
			local Index, Line, Column = 1,1,0
			FileName = FileName or "{none}"
			local cols = {}
			return {
				Back = function()
					Index -= 1
					local Char = sub(Input, Index, Index)
					if Char == newline then
						Line -= 1
						Column = table_remove(cols, #cols)
					else
						Column -= 1
					end
				end,
				Next = function()
					local Char = sub(Input, Index, Index)
					Index += 1
					if Char == newline then
						Line += 1
						table_insert(cols, Column)
						Column = 0
					else
						Column += 1
					end
					return Char, {
						Index = Index,
						Line = Line,
						Column = Column,
						File = FileName
					}
				end,
				Peek = function(length)
					return sub(Input, Index, Index + (length or 1) - 1)
				end,
				EOF = function()
					return Index > #Input
				end,
				Fault = function(Error)
					error(Error .. " (col " .. Column .. ", ln " .. Line .. ", file " .. FileName .. ")", 0)
				end
			}
		end
	end

	local idenCheck, numCheck, opCheck = "abcdefghijklmnopqrstuvwxyz_", "0123456789", "+-*/%^#~=<>:,."
	local blank, dot, equal, openbrak, closebrak, backslash, dash, quote, apos = "", ".", "=", "[", "]", "\\", "-", "\"", "'"
	function Lexer(Code)
		local Input = Stream(Code)
		local Current, LastToken, self
local function Check(Value, Type, Start)
    if Value == "" then return false end
			if Type == Tokens.Identifier then
				return find(idenCheck, lower(Value), 1, true) ~= nil or not Start and find(numCheck, Value, 1, true) ~= nil
			elseif Type == Tokens.Keyword then
				return (Keywords[Value]) and true or false
			elseif Type == Tokens.Number then
				if Value == "." and not Start then
					return true
				end
				return find(numCheck, Value, 1, true) ~= nil
			elseif Type == Tokens.Operator then
				return find(opCheck, Value, 1, true) ~= nil
			end
		end
		local function Next()
			if Current ~= nil then
				local Token = Current
				Current = nil
				return Token
			end
			if Input.EOF() then
				return nil
			end
			local Char, DebugInfo = Input.Next()
			local Result = {
				Type = Tokens.Symbol
			}
			local sValue = Char
if Char == openbrak and self.StringDepth == 0 and self.CommentDepth == 0 then
    local equals = match(Char .. Input.Peek(257), "^%[(=*)%[")
    if equals then self.StringDepth = #equals + 1 end
end
			local resulting = false
			if 0 < self.StringDepth then
				local closer = closebrak .. rep(equal, self.StringDepth - 1) .. closebrak
				Input.Back()
				local Value = blank
				while not Input.EOF() and Input.Peek(#closer) ~= closer do
					Char, DebugInfo = Input.Next()
					Value ..= Char
				end
				if Input.Peek(#closer) == closer then
					for i = 1, #closer do
						Value ..= Input.Next()
					end
					self.StringDepth = 0
				end
				Result.Value = Value
				Result.Type = Tokens.String
				resulting = true
			elseif 0 < self.CommentDepth then
				local closer = closebrak .. rep(equal, self.CommentDepth - 1) .. closebrak
				Input.Back()
				local Value = blank
				while not Input.EOF() and Input.Peek(#closer) ~= closer do
					Char, DebugInfo = Input.Next()
					Value ..= Char
				end
				if Input.Peek(#closer) == closer then
					for i = 1, #closer do
						Value ..= Input.Next()
					end
					self.CommentDepth = 0
				end
				Result.Value = Value
				Result.Type = Tokens.Comment
				resulting = true
			end
if not resulting then
    local bucket = builtinBuckets[Char]
    if bucket then
        for _, k in ipairs(bucket) do
            local rest = Input.Peek(#k)
            local following = sub(rest, #k, #k)
            if sub(rest, 1, #k - 1) == sub(k, 2)
                and not match(following, "[%w_]") then
                Result.Type = Tokens.Builtin
                Result.Value = k
                for _ = 1, #k - 1 do Input.Next() end
                resulting = true
                break
            end
        end
    end
end
			if resulting then
			elseif Check(Char, Tokens.Identifier, true) then
				local Value = Char
				while Check(Input.Peek(), Tokens.Identifier) and not Input.EOF() do
					Value ..= Input.Next()
				end
				Result.Type = Check(Value, Tokens.Keyword) and Tokens.Keyword or Tokens.Identifier
				Result.Value = Value
			elseif Char == dash and Input.Peek() == dash then
				local Value = Char .. Input.Next()
local equals = match(Input.Peek(258), "^%[(=*)%[")
if equals then self.CommentDepth = #equals + 1 end
				if 0 < self.CommentDepth then
					local closer = closebrak .. rep(equal, self.CommentDepth - 1) .. closebrak
					while not Input.EOF() and Input.Peek(#closer) ~= closer do
						Char, DebugInfo = Input.Next()
						Value ..= Char
					end
					if Input.Peek(#closer) == closer then
						for i = 1, #closer do
							Value ..= Input.Next()
						end
						self.CommentDepth = 0
					end
				else
					while not Input.EOF() and not find(newline, Char, 1, true) do
						Char, DebugInfo = Input.Next()
						Value ..= Char
					end
				end
				Result.Value = Value
				Result.Type = Tokens.Comment
			elseif Check(Char, Tokens.Number, true) or Char == dot and Check(Input.Peek(), Tokens.Number, true) then
				local Value = Char
				while Check(Input.Peek(), Tokens.Number) and not Input.EOF() do
					Value ..= Input.Next()
				end
				Result.Value = Value
				Result.Type = Tokens.Number
			elseif Char == quote then
				local Escaped = false
				local String = blank
				Result.Value = quote
				while not Input.EOF() do
					local Char = Input.Next()
					Result.Value ..= Char
					if Escaped then
						String ..= Char
						Escaped = false
					elseif Char == backslash then
						Escaped = true
					elseif Char == quote or Char == newline then
						break
					else
						String ..= Char
					end
				end
				Result.Type = Tokens.String
			elseif Char == apos then
				local Escaped = false
				local String = blank
				Result.Value = apos
				while not Input.EOF() do
					local Char = Input.Next()
					Result.Value ..= Char
					if Escaped then
						String ..= Char
						Escaped = false
					elseif Char == backslash then
						Escaped = true
					elseif Char == apos or Char == newline then
						break
					else
						String ..= Char
					end
				end
				Result.Type = Tokens.String
			elseif Check(Char, Tokens.Operator) then
				Result.Value = Char
				Result.Type = Tokens.Operator
			else
				Result.Value = Char
			end
			Result.TypeName = Tokens[Result.Type]
			LastToken = Result
			return Result
		end
		local function Peek()
			local Result = Next()
			Current = Result
			return Result
		end
		self = {
			Next = Next,
			Peek = Peek,
			EOF = function()
				return Peek() == nil
			end,
			GetLast = function()
				return LastToken
			end,
			CommentDepth = 0,
			StringDepth = 0
		}
		return self
	end
end
function GetResizeDirection(MousePos)
    local FramePos = editor.Editor.AbsolutePosition
    local FrameSize = editor.Editor.AbsoluteSize
    local IsRightEdge = MousePos.X >= FramePos.X + FrameSize.X - ResizeEdgeSize
    local IsBottomEdge = MousePos.Y >= FramePos.Y + FrameSize.Y - ResizeEdgeSize

    if IsRightEdge and IsBottomEdge then return "southeast"
    elseif IsRightEdge then return "east"
    elseif IsBottomEdge then return "south"
    end
    return ""
end

function PerformResize(MousePos)
    local Delta = MousePos - StartMousePos
    local NewSize = StartFrameSize
    local NewEditorSize = StartEditorSize

    if ResizeDirection:find("east") then
        local NewWidth = math.max(MinSize.X.Offset, StartFrameSize.X.Offset + Delta.X)
        NewSize = UDim2.new(0, NewWidth, StartFrameSize.Y.Scale, StartFrameSize.Y.Offset)
        NewEditorSize = UDim2.new(0, StartEditorSize.X.Offset + (NewWidth - StartFrameSize.X.Offset), 
            StartEditorSize.Y.Scale, StartEditorSize.Y.Offset)
    end

    if ResizeDirection:find("south") then
        NewSize = UDim2.new(NewSize.X.Scale, NewSize.X.Offset, 0, 
            math.max(MinSize.Y.Offset, StartFrameSize.Y.Offset + Delta.Y))
    end

    editor.Editor.Size = NewSize
    editor.Editor.Position = StartFramePos
    editor.Size = NewEditorSize
end
local function getLineStarts(codeEditor)
    local cache = codeEditor.PlaceCache
    if cache.lineStarts then return cache.lineStarts end
    local starts = table.create(#codeEditor.Lines)
    local offset = 0
    for i, line in ipairs(codeEditor.Lines) do
        starts[i] = offset
        offset += #line + 1
    end
    cache.lineStarts = starts
    return starts
end

function Place.fromIndex(CodeEditor, Index)
    Index = math.clamp(Index, 0, #CodeEditor.Content)
    local starts = getLineStarts(CodeEditor)
    local lo, hi = 1, #starts
    while lo < hi do
        local mid = floor((lo + hi + 1) / 2)
        if starts[mid] <= Index then lo = mid else hi = mid - 1 end
    end
    local line = CodeEditor.Lines[lo] or ""
    local prefix = sub(line, 1, Index - (starts[lo] or 0))
    return Place.new(#gsub(prefix, tab, TabText), lo - 1)
end

function Place.toIndex(CodeEditor, position)
    local lines = CodeEditor.Lines
    local y = math.clamp(floor(position.Y), 0, #lines - 1)
    local line = lines[y + 1]
    local offset = getLineStarts(CodeEditor)[y + 1]
    local x = max(0, position.X)
    local column = 0
    for i = 1, #line do
        local width = sub(line, i, i) == tab and #TabText or 1
        if x <= column + width then
            return offset + ((x - column < column + width - x) and i - 1 or i)
        end
        column += width
    end
    return offset + #line
end
local Selection = {}
local Side = {Left = 1, Right = 2}
function Selection.new(Start, End, CaretSide)
	return {
		Start = Start,
		End = End,
		Side = CaretSide
	}
end
local Themes = {
	Plain = {
		LineSelection = Color3_fromRGB(46, 46, 46),
		Background = Color3_fromRGB(45, 45, 45),
		Comment = Color3_fromRGB(150, 150, 150),
		Keyword = Color3_fromRGB(204, 153, 204),
		Builtin = Color3_fromRGB(102, 153, 204),
		Number = Color3_fromRGB(250, 145, 85),
		Operator = Color3_fromRGB(102, 204, 204),
		String = Color3_fromRGB(153, 204, 153),
		Text = Color3_fromRGB(204, 204, 204),
		SelectionBackground = Color3_fromRGB(150, 150, 150),
		SelectionColor = Color3_fromRGB(),
		SelectionGentle = Color3_fromRGB(65, 65, 65)
	}
}

local EditorLib = {
	["Place"] = Place,
	["Selection"] = Selection,
	NewTheme = function(Name, Theme)
		Themes[Name] = Theme
	end
}

local TextCursor = {
	Image = "rbxassetid://1188942192",
	HotspotX = 3,
	HotspotY = 8,
	Size = udim2(0, 7, 0, 17)
}
function EditorLib.Initialize(Frame, Options)
	local themestuff = {}
	local function ThemeSet(obj, prop, val)
		themestuff[obj] = themestuff[obj] or {}
		themestuff[obj][prop] = val
	end
	local baseZIndex = Frame.ZIndex
	Options.CaretBlinkingRate = tonumber(Options.CaretBlinkingRate) or .25
	Options.FontSize = tonumber(Options.FontSize or Options.TextSize) or 14
	Options.CaretFocusedOpacity = tonumber(Options.CaretOpacity and Options.CaretOpacity.Focused or Options.CaretFocusedOpacity) or 1
	Options.CaretUnfocusedOpacity = tonumber(Options.CaretOpacity and Options.CaretOpacity.Unfocused or Options.CaretUnfocusedOpacity) or 0
	Options.Theme = typeof(Options.Theme) == "string" and Options.Theme or "Plain"
	local SizeDot = GetTextSize(TextService, ".", Options.FontSize, Options.Font, Vector2_new(1000, 1000))
	local SizeM = GetTextSize(TextService, "m", Options.FontSize, Options.Font, Vector2_new(1000, 1000))
	local SizeAV = GetTextSize(TextService, "AV", Options.FontSize, Options.Font, Vector2_new(1000, 1000))
	local Editor = {
		Content = "",
		Lines = {""},
		Focused = false,
		PlaceCache = {},
		Selection = Selection.new(0, 0, Side.Left),
		LastKeyCode = false,
		UndoStack = {},
		RedoStack = {}
	}
	Editor.StartingSelection = Editor.Selection
	local CharWidth = SizeM.X
	local CharHeight = SizeM.Y + 4
	if (SizeDot.X ~= SizeM.X or SizeDot.Y ~= SizeM.Y) and SizeAV.X ~= SizeM.X + SizeDot.X then
		return error("CodeEditor requires a monospace font with no currying", 2)
	end
	local ContentChangedEvent = newInst("BindableEvent")
	local FocusLostEvent = newInst("BindableEvent")
	local PlayerGui = FindFirstChildOfClass(LocalPlayer, "PlayerGui")
	local Container = newInst("Frame")
	Container.Name = "Container"
	Container.BorderSizePixel = 0
	Container.BackgroundColor3 = Themes[Options.Theme].Background
	ThemeSet(Container, "BackgroundColor3", "Background")
	Container.Size = udim2(1, 0, 1, 0)
	Container.ClipsDescendants = true
	local GutterSize = CharWidth * 4
	local TextArea = newInst("ScrollingFrame")
	TextArea.Name = "TextArea"
	TextArea.BackgroundTransparency = 1
	TextArea.BorderSizePixel = 0
	TextArea.Size = udim2(1, -GutterSize, 1, 0)
	TextArea.Position = udim2(0, GutterSize, 0, 0)
	TextArea.ScrollBarThickness = 10
	TextArea.ScrollBarImageTransparency = 0
	TextArea.ScrollBarImageColor3 = Color3_fromRGB(20, 20, 20)
	TextArea.BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png"
	TextArea.TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png"
	TextArea.ZIndex = 3
	local Gutter = newInst("Frame")
	Gutter.Name = "Gutter"
	Gutter.ZIndex = baseZIndex
	Gutter.BorderSizePixel = 0
	Gutter.BackgroundTransparency = .96
	Gutter.Size = udim2(0, GutterSize - 5, 1.5, 0)
	local GoodMouseDetector = newInst("TextButton")
	GoodMouseDetector.Text = [[]]
	GoodMouseDetector.BackgroundTransparency = 1
	GoodMouseDetector.Size = udim2(1, 0, 1, 0)
	GoodMouseDetector.Position = udim2()
	GoodMouseDetector.Visible = false
	local Scroll = newInst("TextButton")
	Scroll.Name = "VertScroll"
	Scroll.Size = udim2(0, 10, 1, 0)
	Scroll.Position = udim2(1, -10, 0, 0)
	Scroll.BackgroundTransparency = 1
	Scroll.Text = ""
	Scroll.ZIndex = 1000
	Scroll.Parent = Container
	local ScrollBar = newInst("TextButton")
	ScrollBar.Name = "ScrollBar"
	ScrollBar.Size = udim2(1, 0, 0, 36)
	ScrollBar.Position = udim2()
	ScrollBar.Text = ""
	ScrollBar.BackgroundColor3 = Themes[Options.Theme].ScrollBar or Color3_fromRGB(120, 120, 120)
	ScrollBar.BackgroundTransparency = .75
	ScrollBar.BorderSizePixel = 0
	ScrollBar.AutoButtonColor = false
	ScrollBar.ZIndex = 3 + baseZIndex
	ScrollBar.Parent = Scroll
	local CaretIndicator = newInst("Frame")
	CaretIndicator.Name = "CaretIndicator"
	CaretIndicator.Size = udim2(1, 0, 0, 2)
	CaretIndicator.Position = udim2()
	CaretIndicator.BorderSizePixel = 0
	CaretIndicator.BackgroundColor3 = Themes[Options.Theme].Text
	ThemeSet(CaretIndicator, "BackgroundColor3", "Text")
	CaretIndicator.BackgroundTransparency = .29803921568627456
	CaretIndicator.ZIndex = 4 + baseZIndex
	CaretIndicator.Parent = Scroll
	local MarkersFolder = newInst("Folder", Scroll)
	local markers = {}
	local updateMarkers

	do
		local lerp = function(a, b, r)
			return a + r * (b - a)
		end
		function updateMarkers()
			ClearAllChildren(MarkersFolder)
			local Theme = Themes[Options.Theme]
			local Background = Theme.Background
			local Text = Theme.Text
			local ra = Background.r
			local ga = Background.g
			local ba = Background.b
			local rb = Text.r
			local gb = Text.g
			local bb = Text.b
			local r = lerp(ra, rb, .2980392156862745)
			local g = lerp(ga, gb, .2980392156862745)
			local b = lerp(ba, bb, .2980392156862745)
			local color = Color3_new(r, g, b)
			for i, v in ipairs(markers) do
				local Marker = newInst("Frame")
				Marker.BorderSizePixel = 0
				Marker.BackgroundColor3 = color
				Marker.Size = udim2(0, 4, 0, 6)
				Marker.Position = udim2(0, 4, v * CharHeight / TextArea.CanvasSize.Y.Offset, 0)
				Marker.ZIndex = 4 + baseZIndex
				Marker.Parent = MarkersFolder
			end
		end
	end
	do
		Connect(TextArea.Changed, function(property)
			if property == "CanvasSize" or property == "CanvasPosition" then
				Gutter.Position = udim2(0, 0, 0, -TextArea.CanvasPosition.Y)
			end
		end)
	end
	local Theme = Themes[Options.Theme]
	local ScrollBorder = newInst("Frame")
	ScrollBorder.Name = "ScrollBorder"
	ScrollBorder.Position = udim2(0, -1, 0, 0)
	ScrollBorder.Size = udim2(0, 1, 1, 0)
	ScrollBorder.BorderSizePixel = 0
	ScrollBorder.BackgroundColor3 = Color3_fromRGB(34, 34, 34)
	ScrollBorder.Parent = Scroll
	do
		Connect(TextArea.Changed, function(property)
			if property == "CanvasSize" or property == "CanvasPosition" then
				local percent = TextArea.AbsoluteWindowSize.X / TextArea.CanvasSize.X.Offset
				ScrollBar.Size = udim2(percent, 0, 1, 0)
				local max = max(TextArea.CanvasSize.X.Offset - TextArea.AbsoluteWindowSize.X, 0)
				ScrollBar.Position = udim2(0, (max == 0 and 0 or TextArea.CanvasPosition.X / max) * (Scroll.AbsoluteSize.X - ScrollBar.AbsoluteSize.X), 0, 0)
				Scroll.Visible = false
			end
		end)
	end
	local LineSelection = newInst("Frame")
	LineSelection.Name = "LineSelection"
	LineSelection.BackgroundColor3 = Theme.Background
	ThemeSet(LineSelection, "BackgroundColor3", "Background")
	LineSelection.BorderSizePixel = 2
	LineSelection.BorderColor3 = Theme.LineSelection
	ThemeSet(LineSelection, "BorderColor3", "LineSelection")
	LineSelection.Size = udim2(1, -4, 0, CharHeight - 4)
	LineSelection.Position = udim2(0, 2, 0, 2)
	LineSelection.ZIndex = -1 + baseZIndex
	LineSelection.Visible = false
	LineSelection.Parent = TextArea

	local ErrorHighlighter = newInst("Frame")
	ErrorHighlighter.Name = "ErrorHighlighter"
	ErrorHighlighter.BackgroundColor3 = Color3_fromRGB(255, 0, 0)
	ErrorHighlighter.BackgroundTransparency = .9
	ErrorHighlighter.BorderSizePixel = 0
	ErrorHighlighter.Size = udim2(1, -4, 0, CharHeight - 4)
	ErrorHighlighter.Position = udim2(0, 2, 0, 2)
	ErrorHighlighter.ZIndex = 5 + baseZIndex
	ErrorHighlighter.Visible = false
	ErrorHighlighter.Parent = TextArea

	local ErrorMessage = newInst("TextLabel")
	ErrorMessage.Name = "ErrorMessage"
	ErrorMessage.BackgroundColor3 = Theme.Background:Lerp(Color3_new(1, 1, 1), .1)
	ErrorMessage.TextColor3 = Color3_fromRGB(255, 152, 152)
	ErrorMessage.BorderSizePixel = 0
	ErrorMessage.Visible = false
	ErrorMessage.Size = udim2(0, 150, 0, CharHeight - 4)
	ErrorMessage.Position = udim2(0, 2, 0, 2)
	ErrorMessage.ZIndex = 6 + baseZIndex
	ErrorMessage.Parent = Container

	local Tokens = newInst("Frame")
	Tokens.BackgroundTransparency = 1
	Tokens.Name = "Tokens"
	Tokens.Parent = TextArea

	local Selection = newInst("Frame")
	Selection.BackgroundTransparency = 1
	Selection.Name = "Selection"
	Selection.ZIndex = baseZIndex
	Selection.Parent = TextArea

	local TextBox = newInst("TextBox")
	TextBox.BackgroundTransparency = 1
	TextBox.Size = udim2(0, 0, 0, 0)
	TextBox.Position = udim2(-1, 0, -1, 0)
	TextBox.Text = ""
	TextBox.ShowNativeInput = false
	TextBox.MultiLine = true
	TextBox.ClearTextOnFocus = true

	local Caret = newInst("Frame")
	Caret.Name = "Caret"
	Caret.BorderSizePixel = 0
	Caret.BackgroundColor3 = Theme.Text
	ThemeSet(Caret, "BackgroundColor3", "Text")
	Caret.Size = udim2(0, 2, 0, CharHeight)
	Caret.Position = udim2(0, 0, 0, 0)
	Caret.ZIndex = 100
	Caret.Visible = false

	local selectedword = nil
	local tokens = {}

	local function NewToken(Content, Color, Position, Parent)
		local Token = newInst("TextLabel")
		Token.BorderSizePixel = 0
		Token.TextColor3 = Theme[Color]
		Token.BackgroundTransparency = (Content == selectedword) and 0 or 1
		Token.BackgroundColor3 = Theme.SelectionGentle
		Token.Size = udim2(0, CharWidth * #Content, 0, CharHeight)
		Token.Position = udim2(0, Position.X * CharWidth, 0, Position.Y * CharHeight)
		Token.Font = Options.Font
		Token.TextSize = Options.FontSize
		Token.Text = Content
		Token.TextXAlignment = "Left"
		Token.ZIndex = baseZIndex
		Token.Parent = Parent
tokens[Token] = true
return Token
	end

	local function updateselected()
for token in pairs(tokens) do
    token.BackgroundTransparency = (token.Text == selectedword) and 0 or 1
end
		table_clear(markers)
		if selectedword and selectedword ~= "" and selectedword ~= tab then
			for LineNumber = 1, #Editor.Lines do
				local line = Editor.Lines[LineNumber]
				local Dnable = "[^A-Za-z0-9_]"
				local has = false
				if sub(line, 1, #selectedword) == selectedword then
					has = true
				elseif sub(line, #line - #selectedword + 1) == selectedword then
					has = true
				elseif match(line, Dnable .. gsub(selectedword, "%W", "%%%1") .. Dnable) then
					has = true
				end
				if has then
					table_insert(markers, LineNumber - 1)
				end
			end
		end
		updateMarkers()
	end
local DrawnLines = {}
local depth, sdepth = {}, {}
local lexedUntil = 0
local firstDrawn, lastDrawn

local function lexerForLine(lineNumber)
    local stream = Lexer(Editor.Lines[lineNumber] or "")
    stream.CommentDepth = depth[lineNumber - 1] or 0
    stream.StringDepth = sdepth[lineNumber - 1] or 0
    return stream
end

local function recordDepth(lineNumber, stream)
    depth[lineNumber] = stream.CommentDepth
    sdepth[lineNumber] = stream.StringDepth
    if lineNumber == lexedUntil + 1 then lexedUntil = lineNumber end
end

local function ensureLexedThrough(target)
    while lexedUntil < target do
        local number = lexedUntil + 1
        local line = Editor.Lines[number] or ""
        if (depth[number - 1] or 0) > 0 or (sdepth[number - 1] or 0) > 0
            or find(line, "[[", 1, true) or match(line, "%[=+%[") then
            local stream = lexerForLine(number)
            while not stream.EOF() do stream.Next() end
            recordDepth(number, stream)
        else
            depth[number], sdepth[number] = 0, 0
            lexedUntil = number
        end
    end
end

local function DrawTokens()
    local beginLine = max(1, floor(TextArea.CanvasPosition.Y / CharHeight) - 1)
    local endLine = min(#Editor.Lines, ceil((TextArea.CanvasPosition.Y + TextArea.AbsoluteWindowSize.Y) / CharHeight) + 2)
    if beginLine == firstDrawn and endLine == lastDrawn then return end
    firstDrawn, lastDrawn = beginLine, endLine
    for number, row in pairs(DrawnLines) do
        if number < beginLine or number > endLine then
            row.label:Destroy()
            for _, token in ipairs(row.tokens) do
                tokens[token] = nil
                token:Destroy()
            end
            DrawnLines[number] = nil
        end
    end
    ensureLexedThrough(beginLine - 1)
    for number = beginLine, endLine do
        if not DrawnLines[number] then
            local x, y = 0, number - 1
            local label = newInst("TextLabel")
            label.BorderSizePixel = 0
            label.TextColor3 = Color3_fromRGB(144, 145, 139)
            label.BackgroundTransparency = 1
            label.Size = udim2(1, 0, 0, CharHeight)
            label.Position = udim2(0, 0, 0, y * CharHeight)
            label.Font = Options.Font
            label.TextSize = Options.FontSize
            label.TextXAlignment = "Right"
            label.Text = tostring(number)
            label.ZIndex = baseZIndex
            label.Parent = Gutter
            local row = {label = label, tokens = {}}
            DrawnLines[number] = row
            ensureLexedThrough(number - 1)
            local stream = lexerForLine(number)
            while not stream.EOF() do
                local token = stream.Next()
                local value = token.Value
                local expanded = gsub(value, tab, TabText)
                local tokenType = token.TypeName
                if find(" \t\r\n", value, 1, true) == nil then
                    local color = (tokenType == "Identifier" or tokenType == "Symbol") and "Text" or tokenType
                    row.tokens[#row.tokens + 1] = NewToken(expanded, color, Place.new(x, y), Tokens)
                end
                x += #expanded
            end
            recordDepth(number, stream)
        end
    end
end
Connect(TextArea.Changed, function(property)
    if property == "CanvasPosition" or property == "AbsoluteWindowSize" then DrawTokens() end
end)

local function ClearTokensAndSelection()
    table_clear(depth)
    table_clear(sdepth)
    table_clear(DrawnLines)
    table_clear(tokens)
    lexedUntil = 0
    firstDrawn, lastDrawn = nil, nil
    ClearAllChildren(Tokens)
    ClearAllChildren(Selection)
    ClearAllChildren(Gutter)
end

local function SetContent(Content)
    Editor.Content = Content
    table_clear(Editor.PlaceCache)
    Editor.Lines = Split(Content, newline)
    local canvasWidth = 0
    for _, line in ipairs(Editor.Lines) do
        canvasWidth = max(canvasWidth, #gsub(line, tab, TabText) * CharWidth)
    end
    ClearTokensAndSelection()
    TextArea.CanvasSize = udim2(0, max(canvasWidth + 14, TextArea.AbsoluteWindowSize.X), 0,
        (#Editor.Lines - 1) * CharHeight + TextArea.AbsoluteWindowSize.Y)
    DrawTokens()
    ContentChangedEvent:Fire(Editor.Content)
end

local function Write(Content, Start, End)
    SetContent(sub(Editor.Content, 1, Start) .. Content .. sub(Editor.Content, End + 1))
end
	local function UpdateSelection()
		ClearAllChildren(Selection)
		Selection.ZIndex = (Themes[Options.Theme].SelectionColor) and 2 or 1 + baseZIndex
		Tokens.ZIndex = (Themes[Options.Theme].SelectionColor) and 1 or 2 + baseZIndex
		if Editor.Selection.Start == Editor.Selection.End then
			LineSelection.Visible = true
			LineSelection.Position = udim2(0, 2, 0, CharHeight * Place.fromIndex(Editor, Editor.Selection.Start).Y + 2)
		else
			LineSelection.Visible = false
		end
if Editor.Selection.Start ~= Editor.Selection.End then
    local startPlace = Place.fromIndex(Editor, Editor.Selection.Start)
    local endPlace = Place.fromIndex(Editor, Editor.Selection.End)
    for y = startPlace.Y, endPlace.Y do
        local line = gsub(Editor.Lines[y + 1] or "", tab, TabText)
        local startX = y == startPlace.Y and startPlace.X or 0
        local endX = y == endPlace.Y and endPlace.X or #line
        local width = endX - startX + (y < endPlace.Y and 0.5 or 0)
        if width > 0 then
            local color = Themes[Options.Theme].SelectionColor
            local segment = newInst(color and "TextLabel" or "Frame")
            segment.BorderSizePixel = 0
            if color then
                segment.TextColor3 = color
                segment.Font = Options.Font
                segment.TextSize = Options.FontSize
                segment.Text = sub(line, startX + 1, endX)
                segment.TextXAlignment = "Left"
                segment.ZIndex = baseZIndex
            end
            segment.BackgroundColor3 = Themes[Options.Theme].SelectionBackground
            segment.Size = udim2(0, CharWidth * width, 0, CharHeight)
            segment.Position = udim2(0, startX * CharWidth, 0, y * CharHeight)
            segment.Parent = Selection
        end
    end
end
		local NewY = Caret.Position.Y.Offset
		local MinBoundsY = TextArea.CanvasPosition.Y
		local MaxBoundsY = MinBoundsY + TextArea.AbsoluteWindowSize.Y - CharHeight
		if NewY < MinBoundsY then
			TextArea.CanvasPosition = Vector2_new(0, NewY)
		end
		if NewY > MaxBoundsY then
			TextArea.CanvasPosition = Vector2_new(0, NewY - TextArea.AbsoluteWindowSize.Y + CharHeight)
		end
	end
	TextBox.Parent = TextArea
	Caret.Parent = TextArea
	TextArea.Parent = Container
	Gutter.Parent = Container
	Container.Parent = Frame
	local function updateCaret(CaretPlace)
		Caret.Position = udim2(0, CaretPlace.X * CharWidth, 0, CaretPlace.Y * CharHeight)
		CaretIndicator.Position = udim2(0, 0, CaretPlace.Y * CharHeight / TextArea.CanvasSize.Y.Offset, -1)
	end
	local PressedKey, WorkingKey, LeftShift, RightShift, Shift, LeftCtrl, RightCtrl, Ctrl
	local MovementTimeout = tick()
	local BeginSelect, MoveCaret
	local function SetVisibility(Visible)
		Editor.Visible = Visible
	end
	local function selectWord()
		local Index = (Editor.Selection.Side == Side.Right) and Editor.Selection.End or Editor.Selection.Start
		local code = Editor.Content
		local left = max(Index - 1, 0)
		local right = min(Index + 1, #code)
		local Dable = "[A-Za-z0-9_]"
		while left ~= 0 and match(sub(code, left + 1, left + 1), Dable) do
			left -= 1
		end
		while right ~= #code and match(sub(code, right, right), Dable) do
			right += 1
		end
		if not match(sub(code, left + 1, left + 1), Dable) then
			left += 1
		end
		if not match(sub(code, right, right), Dable) then
			right -= 1
		end
		if left < right then
			Editor.Selection.Start = left
			Editor.Selection.End = right
		else
			Editor.Selection.Start = Index
			Editor.Selection.End = Index
		end
	end
	local lastClick, lastCaretPos = 0, 0
	local function PushToUndoStack()
		table_insert(Editor.UndoStack, {
			Content = Editor.Content,
			Selection = {
				Start = Editor.Selection.Start,
				End = Editor.Selection.End,
				Side = Editor.Selection.Side
			},
			LastKeyCode = false
		})
local totalBytes = 0
for _, snapshot in ipairs(Editor.UndoStack) do totalBytes += #snapshot.Content end
while #Editor.UndoStack > 1 and (#Editor.UndoStack > 64 or totalBytes > 16 * 1024 * 1024) do
    local removed = table_remove(Editor.UndoStack, 1)
    totalBytes -= #removed.Content
end
if #Editor.RedoStack > 0 then table_clear(Editor.RedoStack) end
	end
	local function Undo()
		local UndoStack = Editor.UndoStack
		local S = #UndoStack
		if S > 1 then
			local Thing = UndoStack[S - 1]
			for Key, Value in next, Thing do
				Editor[Key] = Value
			end
			Editor.SetContent(Thing.Content)
			table_insert(Editor.RedoStack, table_remove(UndoStack, S))
		end
	end
	local function Redo()
		local RedoStack = Editor.RedoStack
		local S = #RedoStack
		if S > 0 then
			local Thing = RedoStack[S]
			for Key, Value in next, Thing do
				Editor[Key] = Value
			end
			Editor.SetContent(Thing.Content)
			table_insert(Editor.UndoStack, Thing)
			table_remove(RedoStack, S)
		end
	end
	--[[Connect(PlayerMouse.Move, function()
		if BeginSelect then
			local Index = GetIndexAtMouse()
			if typeof(BeginSelect) == "number" then
				BeginSelect = {BeginSelect, BeginSelect}
			end
			local Selection = Editor.Selection
			Selection.Start = min(BeginSelect[1], Index)
			Selection.End = max(BeginSelect[2], Index)
			if Selection.Start ~= Selection.End then
				Selection.Side = Selection.Start == Index and Side.Left or Side.Right
			end
			if BeginSelect[3] then
				selectWord()
				Selection.Start = min(BeginSelect[1], Selection.Start)
				Selection.End = max(BeginSelect[2], Selection.End)
			end
			updateCaret(Place.fromIndex(Editor, Selection.Side == Side.Right and Selection.End or Selection.Start))
			UpdateSelection()
		end
	end)]]
	Connect(TextBox.Focused, function()
		Editor.Focused = true
	end)
	Connect(TextBox.FocusLost, function()
		Editor.Focused = false
		FocusLostEvent:Fire()
		PressedKey = nil
		WorkingKey = nil
	end)
	function MoveCaret(Amount)
		local Direction = Amount < 0 and -1 or 1
		if Amount < 0 then
			Amount = -Amount
		end
		for Index = 1, Amount do
			if Direction == -1 then
				local Start = Editor.Selection.Start
				local End = Editor.Selection.End
				if Shift then
					if Start == End then
						if Start > 0 then
							Editor.Selection.Start = Start - 1
							Editor.Selection.Side = Side.Left
						end
					elseif Editor.Selection.Side == Side.Left then
						if Start > 0 then
							Editor.Selection.Start = Start - 1
						end
					elseif Editor.Selection.Side == Side.Right then
						Editor.Selection.End = End - 1
					end
				elseif Start ~= End then
					Editor.Selection.End = Start
				elseif Start > 0 then
					Editor.Selection.Start = Start - 1
					Editor.Selection.End = End - 1
				end
			elseif Direction == 1 then
				local Start = Editor.Selection.Start
				local End = Editor.Selection.End
				if Shift then
					if Start == End then
						if Start < #Editor.Content then
							Editor.Selection.End = End + 1
							Editor.Selection.Side = Side.Right
						end
					elseif Editor.Selection.Side == Side.Left then
						Editor.Selection.Start = Start + 1
					elseif Editor.Selection.Side == Side.Right and End < #Editor.Content then
						Editor.Selection.End = End + 1
					end
				elseif Start ~= End then
					Editor.Selection.Start = End
				elseif Start < #Editor.Content then
					Editor.Selection.Start = Start + 1
					Editor.Selection.End = End + 1
				end
			end
		end
	end
	local LastKeyCode
	local function ProcessInput(Type, Data)
		MovementTimeout = tick() + .25
		if Type == "Control+Key" then
			LastKeyCode = nil
		elseif Type == "KeyPress" then
			local Dat = Data
			if Dat == Enum.KeyCode.Up then
				Dat = Enum.KeyCode.Down
			end
			if LastKeyCode ~= Dat then
				Editor.StartingSelection.Start = Editor.Selection.Start
				Editor.StartingSelection.End = Editor.Selection.End
				Editor.StartingSelection.Side = Editor.Selection.Side
			end
			LastKeyCode = Dat
		elseif Type == "StringInput" then
			local Start = Editor.Selection.Start
			local End = Editor.Selection.End
			if Data == newline then
				local CaretPlaceInd = Editor.Selection.Start
				if Editor.Selection.Side == Side.Right then
					CaretPlaceInd = Editor.Selection.End
				end
				local CaretPlace = Place.fromIndex(Editor, CaretPlaceInd)
				local CaretLine = Editor.Lines
				CaretLine = CaretLine[CaretPlace.Y + 1]
				CaretLine = sub(CaretLine, 1, CaretPlace.X)
				local TabAmount = 0
				while sub(CaretLine, TabAmount + 1, TabAmount + 1) == tab do
					TabAmount += 1
				end
				Data ..= rep(tab, TabAmount)
				local SpTabAmount = 0
				while sub(CaretLine, SpTabAmount + 1, SpTabAmount + 1) == " " do
					SpTabAmount += 1
				end
				Data ..= gsub(rep(" ", SpTabAmount), TabText, tab)
				Write(Data, Start, End)
				Editor.Selection.Start = Start + #Data
				Editor.Selection.End = Editor.Selection.Start
				PushToUndoStack()
			elseif Data == tab and Editor.Selection.Start ~= Editor.Selection.End then
				local lstart = Place.fromIndex(Editor, Editor.Selection.Start)
				local lend = Place.fromIndex(Editor, Editor.Selection.End)
				local changes = 0
				local change1 = 0
				for i = lstart.Y + 1, lend.Y + 1 do
					local line = Editor.Lines[i]
					local change = 0
					if Shift then
						if sub(line, 1, 1) == tab then
							line = sub(line, 2)
							change = -1
						end
					else
						line = tab .. line
						change = 1
					end
					changes += change
					if i == lstart.Y + 1 then
						change1 = change
					end
					Editor.Lines[i] = line
				end
				SetContent(table_concat(Editor.Lines, newline))
				Editor.Selection.Start += change1
				Editor.Selection.End += changes
				PushToUndoStack()
			else
				Write(Data, Start, End)
				Editor.Selection.Start = Start + #Data
				Editor.Selection.End = Editor.Selection.Start
				PushToUndoStack()
			end
		end
		local CaretPlaceInd = (Editor.Selection.Side == Side.Right) and Editor.Selection.End or Editor.Selection.Start
		local CaretPlace = Place.fromIndex(Editor, CaretPlaceInd)
		updateCaret(CaretPlace)
		UpdateSelection()
	end
	Connect(GetPropertyChangedSignal(TextBox, "Text"), function()
		if TextBox.Text ~= "" then
			ProcessInput("StringInput", (gsub(TextBox.Text, "\r", "")))
			TextBox.Text = ""
		end
	end)
	Connect(UserInputService.InputBegan, function(Input)
		if GetFocusedTextBox(UserInputService) == TextBox and Input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			local KeyCode = Input.KeyCode
			if KeyCode == Enum.KeyCode.LeftShift then
				LeftShift = true
				Shift = true
			elseif KeyCode == Enum.KeyCode.RightShift then
				RightShift = true
				Shift = true
			elseif KeyCode == Enum.KeyCode.LeftControl then
				LeftCtrl = true
				Ctrl = true
			elseif KeyCode == Enum.KeyCode.RightControl then
				RightCtrl = true
				Ctrl = true
			else
				PressedKey = KeyCode
				ProcessInput(not (not Ctrl or Shift) and "Control+Key" or "KeyPress", KeyCode)
				local UniqueID = newproxy()
				WorkingKey = UniqueID
				task.wait(.25)
				if WorkingKey == UniqueID then
					WorkingKey = true
				end
			end
		end
		if Input.UserInputType == Enum.UserInputType.MouseButton1 and editor.Visible then
        	local MousePos = UserInputService:GetMouseLocation()
        	local Direction = GetResizeDirection(MousePos)
        
        	if Direction ~= "" then
            	IsResizing = true
            	ResizeDirection = Direction
            	StartMousePos = MousePos
            	StartFrameSize = editor.Editor.Size
            	StartFramePos = editor.Editor.Position
            	StartEditorSize = editor.Size
        	end
    	end
	end)
	Connect(UserInputService.InputEnded, function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseButton1 and editor.Visible then
			BeginSelect = nil
			IsResizing = false
            ResizeDirection = ""
		end
		if Input.KeyCode == Enum.KeyCode.LeftShift then
			LeftShift = false
		end
		if Input.KeyCode == Enum.KeyCode.RightShift then
			RightShift = false
		end
		if Input.KeyCode == Enum.KeyCode.LeftControl then
			LeftCtrl = false
		end
		if Input.KeyCode == Enum.KeyCode.RightControl then
			RightCtrl = false
		end
		Shift = LeftShift or RightShift
		Ctrl = LeftCtrl or RightCtrl
		if PressedKey == Input.KeyCode then
			PressedKey = nil
			WorkingKey = nil
		end
	end)
	Connect(UserInputService.InputChanged, function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseMovement and IsResizing and editor.Visible then
        	PerformResize(UserInputService:GetMouseLocation())
    	end
	end)
	local Count = 0
	Connect(Heartbeat, function()
		if Count == 0 and WorkingKey == true then
			ProcessInput(not (not Ctrl or Shift) and "Control+Key" or "KeyPress", PressedKey)
		end
		Count = (Count + 1) % 2
	end)
	Editor.Write = Write
	Editor.SetContent = SetContent
	Editor.SetVisibility = SetVisibility
	Editor.PushToUndoStack = PushToUndoStack
	Editor.Undo = Undo
	Editor.Redo = Redo
	function Editor.UpdateTheme(theme)
		for obj, v in next, themestuff do
			for key, value in next, v do
				obj[key] = Themes[theme][value]
			end
		end
Options.Theme = theme
Theme = Themes[theme]
ClearTokensAndSelection()
DrawTokens()
updateMarkers()
	end
	function Editor.HighlightError(Visible, Line, Msg)
		if Visible then
			ErrorHighlighter.Position = udim2(0, 2, 0, CharHeight * Line + 2 - CharHeight)
			ErrorMessage.Text = "Line " .. Line .. " - " .. Msg
			ErrorMessage.Size = udim2(0, ErrorMessage.TextBounds.X + 15, 0, ErrorMessage.TextBounds.Y + 8)
		else
			ErrorMessage.Visible = false
		end
		ErrorHighlighter.Visible = Visible
	end
	Editor.ContentChanged = ContentChangedEvent.Event
	Editor.FocusLost = FocusLostEvent.Event
	TextArea.CanvasPosition = Vector2_zero
	return Editor, TextBox, ClearTokensAndSelection, TextArea
end

local ScriptEditor, EditorGrid, Clear, TxtArea = EditorLib.Initialize(FindFirstChild(editor, "Editor"), {
	Font = Enum.Font.Code,
	TextSize = 16,
	Language = "Luau",
	CaretBlinkingRate = .5
})

local function DebugScriptAt(o, fl)
    if typeof(o) ~= "Instance" then return "Need Instance" end
    local c = o.ClassName
    if c ~= "LocalScript" and c ~= "Script" and c ~= "ModuleScript" then return "bad class: " .. c end

    if not getsenv then return "no getsenv" end

    local env = getsenv(o)
    if type(env) ~= "table" then
        if c == "ModuleScript" then
            local ok, m = pcall(require, o)
            if ok then
                if type(m) == "function" then
                    env = getfenv(m)
                elseif type(m) == "table" then
                    env = m
                end
            end
        end
        if type(env) ~= "table" then return "env not table" end
    end

    local scriptName = o.Name
    local mainFunc = getscriptfunction and getscriptfunction(o)

    local path
    if not o:IsDescendantOf(game) then
        local ancestors = {}
        local current = o
        while current do
            table.insert(ancestors, 1, current.Name)
            current = current.Parent
        end
        if ancestors[1] == "Dex Internal Storage" then
            table.remove(ancestors, 1)
        end
        if ancestors[1] == "Nil Instances" then
            table.remove(ancestors, 1)
        end

        if #ancestors > 0 then
            local pathParts = {"getnilinstances()"}
            for i = 1, #ancestors do
                local name = ancestors[i]
                if name:match("^[%a_][%w_]*$") then
                    table.insert(pathParts, "." .. name)
                else
                    local escapedName = name:gsub('"', '\\"')
                    table.insert(pathParts, "[\"" .. escapedName .. "\"]")
                end
            end
            path = table.concat(pathParts, "")
        else
            path = "getnilinstances()"
        end
    else
        local ancestors = {}
        local current = o
        while current.Parent ~= game do
            table.insert(ancestors, 1, current.Name)
            current = current.Parent
        end
            
        local ServiceName = current.ClassName
            
        local pathParts = {string.format("game:GetService(\"%s\")", ServiceName)}
        for i = 1, #ancestors do
            local name = ancestors[i]
            if name:match("^[%a_][%w_]*$") then
                table.insert(pathParts, "." .. name)
            else
                local escapedName = name:gsub('"', '\\"')
                table.insert(pathParts, "[\"" .. escapedName .. "\"]")
            end
        end
            
        path = table.concat(pathParts, "")
    end

    local function tableToString(t, depth)
        if depth > 3 then return "{...}" end
        if type(t) ~= "table" then return tostring(t) end
        local str = "{"
        local first = true
        for k, v in pairs(t) do
            if not first then str = str .. ", " end
            str = str .. tostring(k) .. "=" .. tableToString(v, depth + 1)
            first = false
        end
        return str .. "}"
    end

    local function getUpvalues(fn)
        local ups = {}
        if not debug.getupvalue then return ups end
        local i = 1
        while true do
            local success, name, val = pcall(debug.getupvalue, fn, i)
            if not success or not name then break end
            local valStr = type(val) == "table" and tableToString(val, 0) or tostring(val)
            table.insert(ups, ("%s=%s"):format(tostring(name), valStr))
            i = i + 1
        end
        return ups
    end

    local function getConstants(fn)
        local cons = {}
        if not debug.getconstant then return cons end
        local i = 1
        while true do
            local success, val = pcall(debug.getconstant, fn, i)
            if not success or val == nil then break end
            local valStr = type(val) == "table" and tableToString(val, 0) or tostring(val)
            table.insert(cons, valStr)
            i = i + 1
        end
        return cons
    end

    local function formatSource(src)
        if src and src:sub(1,1) == "=" then
            return src:sub(2)
        end
        return src or "N/A"
    end

    local function collectNestedFunctions(fn)
        local info = debug.getinfo(fn)
        local hash = getfunctionhash and getfunctionhash(fn) or "N/A"
        local entry = {
            name = tostring(fn) .. " [" .. (info and info.name or "Anonymous Function") .. "]",
            info = info,
            hash = hash,
            source = formatSource(info and info.source),
            upvalues = getUpvalues(fn),
            constants = getConstants(fn),
            children = {}
        }
        local protos = getprotos and getprotos(fn)
        if protos then
            for idx = 1, #protos do
                local closures = getproto and getproto(fn, idx, true)
                if closures then
                    for _, closure in ipairs(closures) do
                        local childEntry = collectNestedFunctions(closure)
                        table.insert(entry.children, childEntry)
                    end
                end
            end
        end
        return entry
    end

    local function printFunctionHierarchy(entry, out, indent)
        table.insert(out, indent .. entry.name .. " (Source: " .. entry.source .. ", Hash: " .. entry.hash .. ")")
        if entry.info then
			table.insert(out, indent .. "  Params: " .. (entry.info.numparams or 0) .. ", Vararg: " .. tostring(entry.info.is_vararg) .. ", Lines: " .. (entry.info.linedefined or 0) .. "-" .. ((entry.info.lastlinedefined ~= 0 and entry.info.lastlinedefined) or fl or 0))
        end
        if #entry.upvalues > 0 then
            table.insert(out, indent .. "  UPVALUES: " .. table.concat(entry.upvalues, ", "))
        end
        if #entry.constants > 0 then
            table.insert(out, indent .. "  CONSTANTS: " .. table.concat(entry.constants, ", "))
        end
        if #entry.children > 0 then
            table.insert(out, indent .. "  INLINE CLOSURE:")
            for _, child in ipairs(entry.children) do
                printFunctionHierarchy(child, out, indent .. "    ")
            end
        end
    end

    local envTables = {}
    for k, v in pairs(env) do
        if type(v) == "table" then
            local size = 0
            for _ in pairs(v) do size = size + 1 end
            envTables[tostring(k)] = size
        end
    end

    local gcFunctions = {}
    local gc = getgc(true)
    for _, obj in ipairs(gc) do
        if type(obj) == "function" then
            local fenv = getfenv(obj)
            if fenv and fenv.script == o then
                local rootEntry = collectNestedFunctions(obj)
                table.insert(gcFunctions, rootEntry)
            end
        end
    end

    local scriptThreads = {}
    local mainThread = getscriptthread and getscriptthread(o)
    if mainThread then
        local threadInfo = debug.getinfo(mainThread)
        table.insert(scriptThreads, {
            name = "Main Thread",
            thread = mainThread,
            info = threadInfo,
            status = coroutine.status(mainThread)
        })
    end
    for _, v in ipairs(getgc(true)) do
        if typeof(v) == "thread" and v ~= mainThread then
            local threadInfo = debug.getinfo(v)
            if threadInfo and threadInfo.source and threadInfo.source:find(scriptName) then
                table.insert(scriptThreads, {
                    name = threadInfo.name or "Unnamed Thread",
                    thread = v,
                    info = threadInfo,
                    status = coroutine.status(v)
                })
            end
        end
    end

    local out = {}
    table.insert(out, "=== SCRIPT DEBUG REPORT ===")
    table.insert(out, "SCRIPT PATH: " .. path)
    table.insert(out, "SCRIPT TYPE/CLASS: " .. c)
    table.insert(out, "")

    local envTableList = {}
    for n, size in pairs(envTables) do
        table.insert(envTableList, n .. "[" .. size .. "]")
    end
    if #envTableList > 0 then
        table.insert(out, "ENVIRONMENT TABLES: " .. table.concat(envTableList, ", "))
    else
        table.insert(out, "No tables in environment.")
    end
    table.insert(out, "")

    if #gcFunctions > 0 then
        table.insert(out, "--- GC FUNCTIONS (" .. #gcFunctions .. ") ---")
        for i, rootEntry in ipairs(gcFunctions) do
            table.insert(out, "GC FUNC #" .. i .. ": " .. rootEntry.name .. " (Source: " .. rootEntry.source .. ", Hash: " .. rootEntry.hash .. ")")
            if rootEntry.info then
				table.insert(out, "  Params: " .. (rootEntry.info.numparams or 0) .. ", Vararg: " .. tostring(rootEntry.info.is_vararg) .. ", Lines: " .. (rootEntry.info.linedefined or 0) .. "-" .. ((rootEntry.info.lastlinedefined ~= 0 and rootEntry.info.lastlinedefined) or fl or 0))
            end
            if #rootEntry.upvalues > 0 then
                table.insert(out, "  UPVALUES: " .. table.concat(rootEntry.upvalues, ", "))
            end
            if #rootEntry.constants > 0 then
                table.insert(out, "  CONSTANTS: " .. table.concat(rootEntry.constants, ", "))
            end
            if #rootEntry.children > 0 then
                table.insert(out, "  INLINE CLOSURE:")
                for _, child in ipairs(rootEntry.children) do
                    printFunctionHierarchy(child, out, "    ")
                end
            end
            table.insert(out, "")
        end
    else
        table.insert(out, "No functions in GC associated with script.")
    end
    table.insert(out, "")

    if #scriptThreads > 0 then
        table.insert(out, "--- SCRIPT THREADS (" .. #scriptThreads .. ") ---")
        for i, thr in ipairs(scriptThreads) do
            table.insert(out, string.format("THREAD #%d: %s (Status: %s)", i, thr.name, thr.status or "N/A"))
            if thr.info then
                table.insert(out, string.format("  Source: %s, Lines: %d-%d", formatSource(thr.info.source), thr.info.linedefined or 0, thr.info.lastlinedefined or 0))
            end
            table.insert(out, "")
        end
    else
        table.insert(out, "No threads associated with script.")
    end

    return table.concat(out, "\n")
end

local cacheOrder, cacheBytes = {}, 0
local function cacheDocument(id, text)
    local maxBytes = 8 * 1024 * 1024
    if #text > maxBytes then return end
    if cache[id] then return end
    while #cacheOrder > 0 and (#cacheOrder >= 16 or cacheBytes + #text > maxBytes) do
        local old = table_remove(cacheOrder, 1)
        cacheBytes -= #cache[old]
        cache[old] = nil
    end
    cache[id] = text
    cacheOrder[#cacheOrder + 1] = id
    cacheBytes += #text
end

local function openScript(o)
	CurrentScript = o
    EditorGrid.Text = ""
    local Triggers = {'--This script could not be decompiled due to it having no bytecode', '"--This script could not be decompiled due to it having no bytecode"'}
    local id = o:GetDebugId()
    if cache[id] then
        ScriptEditor.SetContent(cache[id])
    else
local ok, rawGuid = pcall(gethiddenproperty, o, "ScriptGuid")
local guid = ok and rawGuid ~= nil and tostring(rawGuid) or ""
if guid == "" then guid = "{Couldn't grab SGUID}" end
    	local path
    	if not o:IsDescendantOf(game) then
        	local ancestors = {}
        	local current = o
        	while current do
            	table.insert(ancestors, 1, current.Name)
            	current = current.Parent
        	end
        	if ancestors[1] == "Dex Internal Storage" then
            	table.remove(ancestors, 1)
        	end
        	if ancestors[1] == "Nil Instances" then
            	table.remove(ancestors, 1)
        	end

        	if #ancestors > 0 then
            	local pathParts = {"getnilinstances()"}
            	for i = 1, #ancestors do
                	local name = ancestors[i]
					if name:match("^[%a_][%w_]*$") then
    					table.insert(pathParts, "." .. name)
					else
    					local escapedName = name:gsub('"', '\\"')
    					table.insert(pathParts, "[\"" .. escapedName .. "\"]")
					end
            	end
            	path = table.concat(pathParts, "")
        	else
            	path = "getnilinstances()"
        	end
		else
            local ancestors = {}
            local current = o
            while current.Parent ~= game do
                table.insert(ancestors, 1, current.Name)
                current = current.Parent
            end
                
            local ServiceName = current.ClassName
                
            local pathParts = {string.format("game:GetService(\"%s\")", ServiceName)}
            for i = 1, #ancestors do
                local name = ancestors[i]
                if name:match("^[%a_][%w_]*$") then
                    table.insert(pathParts, "." .. name)
                else
                    local escapedName = name:gsub('"', '\\"')
                    table.insert(pathParts, "[\"" .. escapedName .. "\"]")
                end
            end
                
            path = table.concat(pathParts, "")
        end
		
		local decompiled
		if IsA(o, "LocalScript") or IsA(o, "ModuleScript") then
			local bytecode = getscriptbytecode(o)
			local Class = o.ClassName
    		if not bytecode or bytecode and string.len(bytecode) == 0 then
				if IsA(o, "LocalScript") then
        			decompiled = format("-- Script GUID: NULL\n-- Script Path: %s (LocalScript)\n-- Electron V3 Decompiler\n-- This script is an electron script.\n-- It can not be viewed.", path)
				else
					decompiled = format("-- Script GUID: NULL\n-- Script Path: %s (ModuleScript)\n-- Electron V3 Decompiler\n-- This script is a Core Script.\n-- It can not be viewed.", path)
				end
    		else
        		decompiled = decompile(o)
				decompiled = decompiled:gsub("^[ \t]*--[^\n]*\n", "") --remove pre-comments
        		if find(decompiled, Triggers[1]) and not find(decompiled, Triggers[2]) then
            		if #o.Source > 0 then
                		decompiled = format("-- Script GUID: %s\n-- Script Path: %s (%s) [Clean Source]\n\n%s\n", guid, path, Class, o.Source)
            		elseif #o.Source <= 0 then
                		decompiled = format("-- Script GUID: %s\n-- Script Path: %s (%s)\n-- Electron V3 Decompiler\n-- This script has no bytecode and no source.\n-- It can not be viewed.", guid, path, Class)
            		end
        		elseif #decompiled <= 0 then
            		decompiled = format("-- Script GUID: %s\n-- Script Path: %s (%s)\n-- Electron V3 Decompiler\n-- Decompiler returned nothing, script has no bytecode or has anti-decompiler implemented.", guid, path, Class)
        		else
            		local lines = {}
            		for line in decompiled:gmatch("[^\r\n]+") do
                		table.insert(lines, line)
            		end
            		if #lines > 0 and lines[1]:match("^%s*%-%-") then
                		table.remove(lines, 1)
                		decompiled = table.concat(lines, "\n")
            		end
            		decompiled = format("-- Script GUID: %s\n-- Script Path: %s (%s)\n%s", guid, path, Class, decompiled)
        		end
    		end
        elseif IsA(o, "Script") then
            local passed = false
            local linkedSource = o.LinkedSource
			if o.RunContext == Enum.RunContext.Client then
				decompiled = decompile(o)
				decompiled = format("-- Script GUID: %s\n-- Script Path: %s (ServerScript) [Client RunContext]\n%s", guid, path, decompiled)
				passed = true
			end
            if linkedSource and #linkedSource >= 1 and not passed then
                local result = tonumber(string.match(linkedSource, "(%d+)"))
                if result then
                    result = format("https://assetdelivery.roblox.com/v1/asset?id=%s", result)
                    decompiled = format("-- Script GUID: %s\n-- Script Path: %s\n-- Open this link in your browser and it will automatically download the source: \n-- %s (ServerScript) [Linked Source]", guid, path, result)
                    passed = true
                end
            end
            if not passed then
                local sourceAssetId, success = gethiddenproperty(o, "SourceAssetId")
                if success and sourceAssetId and sourceAssetId ~= -1 then
                    local asset = LoadLocalAsset(InsertService, "rbxassetid://" .. sourceAssetId)
                    if asset then
                        local source = asset.Source
                        if source and #source > 0 then
                            decompiled = format("-- Script GUID: %s\n-- Script Path: %s (ServerScript) [Legacy RunContext]\n%s", guid, path, source)
                            passed = true
                        end
                    end
                end
            end
        end
if type(decompiled) ~= "string" then decompiled = "-- No source available." end
cacheDocument(id, decompiled)
if CurrentScript ~= o then return end
ScriptEditor.SetContent(decompiled)
    end
if CurrentScript == o then Title.Text = "[Script Viewer] Viewing: " .. o.Name end
end

Connect(OpenScript_Bindable.Event, function(object)
	script.Parent.Visible = true
	openScript(object)
end)

Connect(SaveScript.Activated, function()
	if ScriptEditor.Content ~= "" then
		local fileName, pathName = FileName.Text, ""
		if fileName == "File Name" or FileName == "" then
			fileName = "LocalScript_" .. random(1, 5000)
		end
		fileName ..= ".lua"
		pathName = "DEXV5\\Scripts\\" .. fileName
writefile(pathName, ScriptEditor.Content)
	end
end)

Connect(CopyScript.Activated, function()
	setclipboard(ScriptEditor.Content)
end)

Connect(ClearScript.Activated, function()
	CurrentScript = nil
	ScriptEditor.SetContent("")
	TxtArea.CanvasPosition = Vector2_zero
	Title.Text = "[Script Viewer]"
end)

Connect(DebugScript.Activated, function()
	if not Title.Text:find("Viewing") then return end
local FullLine = #ScriptEditor.Lines
ScriptEditor.SetContent(DebugScriptAt(CurrentScript, FullLine) or "")
end)

Connect(CloseEditor.Activated, function()
	script.Parent.Visible = false
end)
