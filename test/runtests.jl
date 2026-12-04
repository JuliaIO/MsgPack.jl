using Test, MsgPack, Serialization

include("iobuffer.jl")

function can_round_trip(value, T,
                        expected_typed_output = value,
                        expected_any_output = value)
    bytes = pack(value)
    if T <: AbstractArray
        S = eltype(T)
    elseif T <: AbstractDict
        S = valtype(T)
    else
        S = T
    end
    return isequal(unpack(bytes, T; strict=(S,)), expected_typed_output) &&
           isequal(unpack(bytes, T), expected_typed_output) &&
           isequal(unpack(bytes), expected_any_output)
end

# IntegerType

@test can_round_trip(30, UInt8)
@test can_round_trip(-30, Int8)
@test can_round_trip(typemax(UInt8), UInt8)
@test can_round_trip(typemax(UInt16), UInt16)
@test can_round_trip(typemax(UInt32), UInt32)
@test can_round_trip(typemax(UInt64), UInt64)
@test can_round_trip(typemax(Int8), Int8)
@test can_round_trip(typemin(Int8), Int8)
@test can_round_trip(typemax(Int16), Int16)
@test can_round_trip(typemin(Int16), Int16)
@test can_round_trip(typemax(Int32), Int32)
@test can_round_trip(typemin(Int32), Int32)
@test can_round_trip(typemax(Int64), Int64)
@test can_round_trip(typemin(Int64), Int64)

# NilType

@test can_round_trip(nothing, Nothing)
@test can_round_trip(nothing, Missing, missing, nothing)
@test can_round_trip(missing, Missing, missing, nothing)
@test can_round_trip(missing, Nothing, nothing, nothing)

# BooleanType

@test can_round_trip(true, Bool)
@test can_round_trip(false, Bool)

# FloatType

@test can_round_trip(rand(Float32), Float32)
@test can_round_trip(rand(Float64), Float64)

# StringType

@test can_round_trip(join(rand(Char, 9)), String)
@test can_round_trip(join(rand(Char, typemax(UInt8) - 1)), String)
@test can_round_trip(join(rand(Char, typemax(UInt8) + 1)), String)
@test can_round_trip(join(rand(Char, typemax(UInt16) + 1)), String)

let s = :wake_after_sleep_onset_percentage
    @test can_round_trip(s, Symbol, s, string(s))
end

# BinaryType

struct ByteVec
    bytes::Vector{UInt8}
end

Base.:(==)(a::ByteVec, b::ByteVec) = a.bytes == b.bytes

MsgPack.msgpack_type(::Type{ByteVec}) = MsgPack.BinaryType()
MsgPack.to_msgpack(::MsgPack.BinaryType, x::ByteVec) = x.bytes
MsgPack.from_msgpack(::Type{ByteVec}, bytes::Vector{UInt8}) = ByteVec(bytes)

bytes = rand(UInt8, typemax(UInt8))
@test can_round_trip(ByteVec(bytes), ByteVec, ByteVec(bytes), bytes)
bytes = rand(UInt8, typemax(UInt8) + 1)
@test can_round_trip(ByteVec(bytes), ByteVec, ByteVec(bytes), bytes)
bytes = rand(UInt8, typemax(UInt16) + 1)
@test can_round_trip(ByteVec(bytes), ByteVec, ByteVec(bytes), bytes)

# ArrayType

arr = [30, -30, typemax(UInt8), typemax(UInt16), typemax(UInt32), typemax(UInt64),
       typemax(Int8), typemin(Int8), typemax(Int16), typemin(Int16), typemax(Int32),
       typemin(Int32), typemax(Int64), typemin(Int64), nothing, rand(Float32),
       rand(Float64), true, false, join(rand(Char, typemax(UInt8) - 1))]

push!(arr, deepcopy(arr))

@test can_round_trip(arr, Vector{Any})
for x in arr
    T = Vector{typeof(x)}
    A = MsgPack.ArrayView{typeof(x)}
    a = fill(x, 9)
    @test can_round_trip(a, T)
    @test can_round_trip(a, A)
    a = fill(x, typemax(UInt8) - 1)
    @test can_round_trip(a, T)
    @test can_round_trip(a, A)
    a = fill(x, typemax(UInt8) + 1)
    @test can_round_trip(a, T)
    @test can_round_trip(a, A)
    a = fill(x, typemax(UInt16) + 1)
    @test can_round_trip(a, T)
    @test can_round_trip(a, A)
end

tup = (arr...,)
@test can_round_trip(tup, Tuple, tup, arr)

@test can_round_trip(tup, typeof(tup), tup, arr)

@test can_round_trip((true, tup), typeof((true, tup)), (true, tup), [true, arr])

set = Set(arr)
@test can_round_trip(set, Set, set, collect(set))

# MapType

dict = Dict(zip(arr, reverse(arr)))

@test can_round_trip(dict, Dict{Any,Any})
for v in values(dict)
    T = Dict{Int,typeof(v)}
    M = MsgPack.MapView{Int,typeof(v)}
    d = Dict(zip(1:9, fill(v, 9)))
    m = unpack(pack(d), M)
    @test length(m) == length(d)
    for i in 1:length(d)
        @test m[i] == d[i]
        @test get(() -> nothing, m, i + 1) == get(() -> nothing, d, i + 1)
        @test get(m, i + 1, nothing) == get(d, i + 1, nothing)
    end
    @test Set(collect(m)) == Set(collect(d))
    @test Set(collect(keys(m))) == Set(collect(keys(d)))
    @test Set(collect(values(m))) == Set(collect(values(d)))
    @test can_round_trip(d, T)
    @test can_round_trip(d, M)
    d = Dict(zip(1:(typemax(UInt8) - 1), fill(v, typemax(UInt8) - 1)))
    @test can_round_trip(d, T)
    @test can_round_trip(d, M)
    d = Dict(zip(1:(typemax(UInt8) + 1), fill(v, typemax(UInt8) + 1)))
    @test can_round_trip(d, T)
    @test can_round_trip(d, M)
    d = Dict(zip(1:(typemax(UInt16) + 1), fill(v, typemax(UInt16) + 1)))
    @test can_round_trip(d, T)
    @test can_round_trip(d, M)
end

namedtup = (x = arr[1], y = arr[2], z = arr[3], others = arr[4:end])
namedtup_dict = Dict((string(k) => v for (k, v) in pairs(namedtup))...)
@test can_round_trip(namedtup, NamedTuple{keys(namedtup),<:Tuple}, namedtup, namedtup_dict)

arr = [dict]
@test can_round_trip(arr, MsgPack.ArrayView{MsgPack.MapView{Any,Any}})

# StructType

struct Bar{T}
    a::T
    b::T
end

Base.:(==)(a::Bar, b::Bar) = a.a == b.a && a.b == b.b

MsgPack.construct(::Type{T}, args...) where {T<:Bar} = T(promote(args...)...)

MsgPack.msgpack_type(::Type{<:Bar}) = MsgPack.StructType()

struct Foo{T,S}
    x::Union{Nothing,T}
    y::Vector{S}
    z::Bar{T}
end

Base.:(==)(a::Foo, b::Foo) = a.x == b.x && a.y == b.y && a.z == b.z

MsgPack.msgpack_type(::Type{<:Foo}) = MsgPack.StructType()

foo = Foo{Int,String}(nothing, String["abc", join(rand(Char,typemax(UInt16)))],
                      Bar(rand(Int), rand(Int)))
foo_dict = Dict("x" => foo.x, "y" => foo.y, "z" => Dict("a" => foo.z.a, "b" => foo.z.b))
@test can_round_trip(foo, typeof(foo), foo, foo_dict)

foo = Foo{Float64,Char}(rand(), rand('a':'z', 100), Bar(rand(), rand()))
foo_dict = Dict("x" => foo.x, "y" => map(string, foo.y), "z" => Dict("a" => foo.z.a, "b" => foo.z.b))
@test can_round_trip(foo, typeof(foo), foo, foo_dict)

arr = [foo, foo]
@test can_round_trip(arr, MsgPack.ArrayView{typeof(foo)}, arr, [foo_dict, foo_dict])

mutable struct MBar{T}
    a::T
    b::T
    MBar{T}() where {T} = new{T}()
end

Base.:(==)(a::MBar, b::MBar) = a.a == b.a && a.b == b.b

MsgPack.msgpack_type(::Type{<:MBar}) = MsgPack.StructType()

function MsgPack.construct(::Type{T}, a, b) where {T<:MBar}
    bar = T()
    bar.a = a
    bar.b = b
    return bar
end

mutable struct MFoo{T,S}
    x::Union{Nothing,T}
    y::Vector{S}
    z::MBar{T}
    MFoo{T,S}() where {T,S} = new{T,S}()
end

Base.:(==)(a::MFoo, b::MFoo) = a.x == b.x && a.y == b.y && a.z == b.z

MsgPack.msgpack_type(::Type{<:MFoo}) = MsgPack.StructType()

function MsgPack.construct(::Type{T}, x, y, z) where {T<:MFoo}
    foo = T()
    foo.x = x
    foo.y = y
    foo.z = z
    return foo
end

foo = MFoo{Int,String}()
foo.x = nothing
foo.y = String["abc", join(rand(Char, typemax(UInt16)))]
foo.z = (z = MBar{Int}(); z.a = rand(Int); z.b = rand(Int); z)
foo_dict = Dict("x" => foo.x, "y" => foo.y, "z" => Dict("a" => foo.z.a, "b" => foo.z.b))
@test can_round_trip(foo, typeof(foo), foo, foo_dict)

foo = MFoo{Float64,Char}()
foo.x = rand()
foo.y = rand('a':'z', 100)
foo.z = (z = MBar{Float64}(); z.a = rand(); z.b = rand(); z)
foo_dict = Dict("x" => foo.x, "y" => map(string, foo.y), "z" => Dict("a" => foo.z.a, "b" => foo.z.b))
@test can_round_trip(foo, typeof(foo), foo, foo_dict)

arr = [foo, foo]
@test can_round_trip(arr, MsgPack.ArrayView{typeof(foo)}, arr, [foo_dict, foo_dict])

struct LargeStruct
    x1::Int64
    x2::Int64
    x3::Int64
    x4::Int64
    x5::Int64
    x6::Int64
    x7::Int64
    x8::Int64
    x9::Int64
    x10::Int64
    x11::Int64
    x12::Int64
    x13::Int64
    x14::Int64
    x15::Int64
    x16::Int64
    x17::Int64
    x18::Int64
    x19::Int64
    x20::Int64
    x21::Int64
    x22::Int64
    x23::Int64
    x24::Int64
    x25::Int64
    x26::Int64
    x27::Int64
    x28::Int64
    x29::Int64
    x30::Int64
    x31::Int64
    x32::Int64
    x33::Int64
    x34::Int64
    x35::Int64
    x36::Int64
    x37::Int64
    x38::Int64
    x39::Int64
    x40::Int64
end

MsgPack.msgpack_type(::Type{<:LargeStruct}) = MsgPack.StructType()

largestruct = LargeStruct((101:140)...)

largestruct_dict = Dict("x$i" => 100+i for i in 1:40)

@test can_round_trip(largestruct, typeof(largestruct), largestruct, largestruct_dict)

# ExtensionType

type = 123
data = (io = IOBuffer(); serialize(io, arr); take!(io))
@test MsgPack.Ext(type, data) === MsgPack.Extension(type, data)
ext = MsgPack.extserialize(type, arr)
@test ext.type == type
@test ext.data == data
ext_type, ext_arr = MsgPack.extdeserialize(ext)
@test ext_type == ext.type
@test ext_arr == arr

ext = MsgPack.Extension(4, [0xbb])
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(-32, [0x56, 0x8d])
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(-123, [0x80, 0x7c, 0x8b, 0xf8])
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(111, [0x04, 0x16, 0x94, 0x13, 0x0a, 0x7d, 0x6f, 0x0c])
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(79, [0x00, 0x30, 0xd5, 0x64, 0x0f, 0x8d, 0x92, 0x90,
                             0x98, 0x99, 0x14, 0x57, 0x0e, 0x8d, 0xf1, 0x3a])
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(-118, [0xc7, 0x00, 0x8a])
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(50, [0x62, 0x4c, 0x7c, 0x0f, 0x86, 0x04])
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(78, rand(UInt8, typemax(UInt8) - 1))
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(32, rand(UInt8, typemax(UInt8) + 1))
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(-14, rand(UInt8, typemax(UInt16) + 1))
@test can_round_trip(ext, MsgPack.Extension)
ext = MsgPack.Extension(84, UInt8[])
@test can_round_trip(ext, MsgPack.Extension)

# wire format: spec-defined golden bytes (guards the big-endian fast path
# beyond round-tripping - a reader/writer that agree on the wrong byte order
# would still round-trip)

@test pack(typemax(UInt16)) == UInt8[0xcd, 0xff, 0xff]
@test pack(typemax(UInt32)) == UInt8[0xce, 0xff, 0xff, 0xff, 0xff]
@test pack(typemax(UInt64)) == UInt8[0xcf, fill(0xff, 8)...]
@test pack(typemin(Int16)) == UInt8[0xd1, 0x80, 0x00]
@test pack(typemin(Int32)) == UInt8[0xd2, 0x80, 0x00, 0x00, 0x00]
@test pack(typemin(Int64)) == UInt8[0xd3, 0x80, fill(0x00, 7)...]
@test pack(1.5) == UInt8[0xcb, reverse(reinterpret(UInt8, [1.5]))...]
@test pack("a"^300) == UInt8[0xda, 0x01, 0x2c, codeunits("a"^300)...]

# pack(x; sizehint): same bytes regardless of initial capacity

payload = Any[1, "two", 3.0, Dict("a" => collect(1:1000))]
let reference = pack(payload)
    @test pack(payload; sizehint = 1) == reference     # forces buffer growth
    @test pack(payload; sizehint = 2^20) == reference  # oversized
end

# the IOBuffer fast path, the non-append IOBuffer branch, and the generic IO
# fallback must produce identical bytes

let reference = pack(payload)
    io = IOBuffer() # append = false branch of write_be
    pack(io, payload)
    @test take!(io) == reference

    mktemp() do path, file_io # generic `IO` fallback (IOStream)
        pack(file_io, payload)
        close(file_io)
        @test read(path) == reference
    end
end

# non-strict struct decoding edge cases (field-match code is generated per
# struct type): unknown keys are skipped, key order doesn't matter, missing
# fields surface as FieldNotFound to `construct`

struct BarDefaults
    a::Int
    b::Int
end

MsgPack.msgpack_type(::Type{BarDefaults}) = MsgPack.StructType()

function MsgPack.construct(::Type{BarDefaults}, a, b)
    a isa MsgPack.FieldNotFound && (a = -1)
    b isa MsgPack.FieldNotFound && (b = -2)
    return BarDefaults(a, b)
end

# unknown keys (before, between, after known ones) are skipped
@test unpack(pack((junk = 99, a = 1, alsojunk = [1, 2, 3], b = 2, more = "x")), BarDefaults) == BarDefaults(1, 2)
# key order doesn't matter
@test unpack(pack((b = 2, a = 1)), BarDefaults) == BarDefaults(1, 2)
# missing fields surface as FieldNotFound
@test unpack(pack((b = 2,)), BarDefaults) == BarDefaults(-1, 2)
@test unpack(pack(Dict{String, Int}()), BarDefaults) == BarDefaults(-1, -2)
# duplicate keys: the last occurrence wins (pack a map with a repeated key by hand)
let io = IOBuffer()
    write(io, MsgPack.magic_byte_min(MsgPack.MapFixFormat) | UInt8(3))
    pack(io, "a"); pack(io, 1)
    pack(io, "a"); pack(io, 10)
    pack(io, "b"); pack(io, 2)
    @test unpack(take!(io), BarDefaults) == BarDefaults(10, 2)
end

# invalid_pack reports types (not the value) in its message
let err = try; pack(typemax(UInt128)); nothing; catch e; e; end
    @test err isa ErrorException
    @test occursin("UInt128", err.msg)
    @test occursin("IntegerType", err.msg)
    @test !occursin(string(typemax(UInt128)), err.msg)
end

# truncated input throws an EOFError instead of reading past the end of the
# buffer (#57, #68)
@testset "truncated input" begin
    values = Any[
        "abc",                                           # fixstr
        repeat("z", 100),                                # str8
        repeat("y", 300),                                # str16
        repeat("x", 70_000),                             # str32
        ByteVec(rand(UInt8, 3)),                         # bin8
        ByteVec(rand(UInt8, 300)),                       # bin16
        ByteVec(rand(UInt8, 70_000)),                    # bin32
        MsgPack.Extension(1, rand(UInt8, 4)),            # fixext4
        MsgPack.Extension(2, rand(UInt8, 10)),           # ext8
        [1, "two", 3.0, nothing, true],                  # array
        Dict("a" => repeat("z", 100), "b" => [1, 2]),    # map (the example in #68)
        (a = UInt16(300), b = -40_000, c = Float32(1.5)),
    ]
    for value in values
        bytes = pack(value)
        stop = length(bytes) - 1
        # every prefix of the small payloads, both ends of the large ones
        cuts = stop < 400 ? (0:stop) : unique([0:300; (stop - 300):stop])
        for n in cuts
            @test_throws EOFError unpack(bytes[1:n])
        end
    end

    # typed unpacking into strings, symbols and binary
    @test_throws EOFError unpack(pack("abcdef")[1:4], String)
    @test_throws EOFError unpack(pack("abcdef")[1:4], Symbol)
    @test_throws EOFError unpack(pack(ByteVec(rand(UInt8, 6)))[1:4], ByteVec)

    # the reproducer from #57: a str32 header that claims ~90 MB
    @test_throws EOFError unpack(UInt8[0xdb, 0x05, 'a', 'b', 'c', 'd', 'e'])

    # generic `IO` fallback (IOStream)
    for value in (Dict("a" => repeat("z", 100)), ByteVec(rand(UInt8, 300)), MsgPack.Extension(3, rand(UInt8, 10)))
        mktemp() do path, io
            write(io, pack(value)[1:10])
            close(io)
            @test_throws EOFError open(unpack, path)
        end
    end
end

using Aqua
Aqua.test_all(MsgPack; ambiguities=false)
