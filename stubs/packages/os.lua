------------------------------------------------------------------------------
--- os
------------------------------------------------------------------------------

--- @class os
--- @field clock fun():number @returns the time in seconds
--- @field date fun():string @returns the current date.
--- @field difftime fun(t2:number, t1:number):number @returns the difference between two times.
--- @field execute fun(command:string):number @executes a command.
--- @field getenv fun(var:string):string @returns the value of an environment variable.
--- @field open_uri fun(uri:string) @opens a URI.
--- @field remove fun(filename:string) @removes a file.
--- @field time fun():number @returns the current time.
--- @type os
os = {}
