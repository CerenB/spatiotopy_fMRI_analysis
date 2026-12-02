function unfold(SC, varargin)
%UNFOLD Unfolds a structure.
%   UNFOLD(SC) displays the content of a variable recursively.
%   UNFOLD(SC,NAME) uses NAME as the name of SC.
%   UNFOLD(SC,SHOW) If SHOW is false only fieldnames/sizes shown.
%   UNFOLD(SC,NAME,SHOW) Combines NAME and SHOW parameters.
%
% R.F. Tap: 15-6-2005, 7-12-2005, 5-1-2006, 3-4-2006

[Name, show] = parseInputs(SC, varargin);

if isstruct(SC)
  unfoldStruct(SC, Name, show);
elseif iscell(SC)
  unfoldCell(SC, Name, show);
else
  disp(Name);
  if show
    disp(SC);
  end
end

end

function [Name, show] = parseInputs(SC, varargin)
%% Parse and validate input arguments

switch nargin - 1
  case 0
    Name = inputname(1);
    show = true;
  case 1
    [Name, show] = parseOneArg(varargin{1});
  case 2
    [Name, show] = parseTwoArgs(varargin{1}, varargin{2});
  otherwise
    error('Invalid number of input arguments');
end

end

function [Name, show] = parseOneArg(arg1)
%% Parse single optional argument

if islogical(arg1)
  Name = inputname(1);
  show = arg1;
elseif ischar(arg1)
  Name = arg1;
  show = true;
else
  error('Second input argument must be a string or a logical');
end

end

function [Name, show] = parseTwoArgs(arg1, arg2)
%% Parse two optional arguments

if ~ischar(arg1)
  error('Second input argument must be a string');
end
if ~islogical(arg2)
  error('Third input argument must be a logical');
end

Name = arg1;
show = arg2;

end

function unfoldStruct(SC, Name, show)
%% Recursively display structure with optional details
% Iterates through each element of structure array SC.
% For each field, checks if it contains: substruct (recurse), cell (unfold),
% or scalar/array data (display). Formats names with indices for arrays.

NS = numel(SC);
hmax = ifthenelse(show, NS, min(1, NS));

for h = 1:hmax
  F = fieldnames(SC(h));
  NF = length(F);
  
  for i = 1:NF
    Namei = getStructFieldName(Name, SC, h, F{i}, NS, show);
    
    if isstruct(SC(h).(F{i}))
      % Recursively unfold nested structure
      unfold(SC(h).(F{i}), Namei, show);
    elseif iscell(SC(h).(F{i}))
      % Unfold cell array contents
      unfoldCellField(SC(h).(F{i}), Namei, show);
    else
      % Display scalar/array data
      disp(Namei);
      if show
        disp(SC(h).(F{i}));
      end
    end
  end
end

end

function Namei = getStructFieldName(Name, SC, h, field, NS, show)
%% Generate field name string for display

if NS > 1
  siz = size(SC);
  Namei = [Name '(' ind2str(siz, h) ').' field];
else
  Namei = [Name '.' field];
end

end

function unfoldCellField(cellField, Name, show)
%% Display cell array contents
% Iterates through cell array elements. If show=true, displays all.
% If show=false, displays only dimensions and structure.

siz = size(cellField);
NC = numel(cellField);
jmax = ifthenelse(show, NC, 1);

for j = 1:jmax
  Namej = [Name '{' ind2str(siz, j) '}'];
  disp(Namej);
  if show
    disp(cellField{j});
  end
end

end

function unfoldCell(SC, Name, show)
%% Recursively display cell array

siz = size(SC);
for i = 1:numel(SC)
  Namei = [Name '{' ind2str(siz, i) '}'];
  unfold(SC{i}, Namei, show);
end

end

function result = ifthenelse(condition, trueVal, falseVal)
%% Simple ternary operator

if condition
  result = trueVal;
else
  result = falseVal;
end

end

function str = ind2str(siz, ndx)
%% Convert index to subscript string

n = length(siz);
if n == 2
  if siz(1) == 1
    siz = siz(2);
    n = 1;
  elseif siz(2) == 1
    siz = siz(1);
    n = 1;
  end
end

k = [1 cumprod(siz(1:end - 1))];
ndx = ndx - 1;
str = '';

for i = n:-1:1
  v = floor(ndx / k(i)) + 1;
  if i == n
    str = num2str(v);
  else
    str = [num2str(v) ',' str];
  end
  ndx = rem(ndx, k(i));
end

end
