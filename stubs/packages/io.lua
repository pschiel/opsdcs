------------------------------------------------------------------------------
--- io
------------------------------------------------------------------------------

--- @class io
--- @field read fun()
--- @field write fun()
--- @field close fun() @closes a file.
--- @field lines fun()
--- @field flush fun()
--- @field open fun(filename:string, mode:string):file @opens a file.
--- @field __gc fun()
--- @type io
io = {}
