.class public Lcom/narvii/util/NativeHelper;
.super Ljava/lang/Object;
.source "NativeHelper.java"


# static fields
.field public static final A:Z

.field public static final VERSION:I = 0x1

.field private static final hexArray:[C


# direct methods
.method static constructor <clinit>()V
    .locals 4

    .prologue
    .line 15
    const/4 v0, 0x0

    .line 17
    .local v0, "a":Z
    :try_start_0
    const-string v2, "nh"

    invoke-static {v2}, Ljava/lang/System;->loadLibrary(Ljava/lang/String;)V

    .line 18
    invoke-static {}, Lcom/narvii/util/NativeHelper;->a()Z
    :try_end_0
    .catch Ljava/lang/Throwable; {:try_start_0 .. :try_end_0} :catch_0

    move-result v0

    .line 22
    :goto_0
    sput-boolean v0, Lcom/narvii/util/NativeHelper;->A:Z

    .line 101
    const-string v2, "0123456789ABCDEF"

    invoke-virtual {v2}, Ljava/lang/String;->toCharArray()[C

    move-result-object v2

    sput-object v2, Lcom/narvii/util/NativeHelper;->hexArray:[C

    return-void

    .line 19
    :catch_0
    move-exception v1

    .line 20
    .local v1, "t":Ljava/lang/Throwable;
    const-string v2, "nh"

    const-string v3, "failed to load native helper"

    invoke-static {v2, v3}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;)V

    goto :goto_0
.end method

.method public constructor <init>()V
    .locals 0

    .prologue
    .line 10
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method public static B([BI)[B
    .locals 5
    .param p0, "bytes"    # [B
    .param p1, "mode"    # I

    .prologue
    .line 52
    sget-boolean v2, Lcom/narvii/util/NativeHelper;->A:Z

    if-eqz v2, :cond_1

    .line 54
    :try_start_0
    array-length v2, p0

    new-array v1, v2, [B

    .line 55
    .local v1, "result":[B
    invoke-static {p0, v1, p1}, Lcom/narvii/util/NativeHelper;->b([B[BI)Z

    move-result v2

    if-eqz v2, :cond_0

    .line 65
    .end local v1    # "result":[B
    :goto_0
    return-object v1

    .line 58
    .restart local v1    # "result":[B
    :cond_0
    const-string v2, "nh"

    new-instance v3, Ljava/lang/StringBuilder;

    invoke-direct {v3}, Ljava/lang/StringBuilder;-><init>()V

    const-string v4, "ndk shield fail with code "

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    invoke-static {}, Lcom/narvii/util/NativeHelper;->errc()I

    move-result v4

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object v3

    const-string v4, ": "

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    .line 59
    invoke-static {}, Lcom/narvii/util/NativeHelper;->errs()Ljava/lang/String;

    move-result-object v4

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    invoke-virtual {v3}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v3

    .line 58
    invoke-static {v2, v3}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    .end local v1    # "result":[B
    :cond_1
    :goto_1
    move-object v1, p0

    .line 65
    goto :goto_0

    .line 61
    :catch_0
    move-exception v0

    .line 62
    .local v0, "e":Ljava/lang/Exception;
    const-string v2, "nh"

    const-string v3, "ndk shield fails with b()"

    invoke-static {v2, v3, v0}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)V

    goto :goto_1
.end method

.method public static Bd([B)Ljava/lang/String;
    .locals 6
    .param p0, "bytes"    # [B

    .prologue
    const/4 v5, 0x0

    .line 140
    invoke-static {p0, v5}, Lcom/narvii/util/NativeHelper;->B([BI)[B

    move-result-object p0

    .line 141
    array-length v1, p0

    .line 142
    .local v1, "n":I
    add-int/lit8 v0, v1, -0x1

    .local v0, "i":I
    :goto_0
    if-ltz v0, :cond_1

    add-int/lit8 v3, v1, -0x10

    if-lt v0, v3, :cond_1

    .line 143
    aget-byte v3, p0, v0

    if-eqz v3, :cond_0

    .line 144
    new-instance v2, Ljava/lang/String;

    add-int/lit8 v3, v0, 0x1

    sget-object v4, Lcom/narvii/util/Utils;->UTF_8:Ljava/nio/charset/Charset;

    invoke-direct {v2, p0, v5, v3, v4}, Ljava/lang/String;-><init>([BIILjava/nio/charset/Charset;)V

    .line 148
    :goto_1
    return-object v2

    .line 142
    :cond_0
    add-int/lit8 v0, v0, -0x1

    goto :goto_0

    .line 148
    :cond_1
    new-instance v2, Ljava/lang/String;

    sget-object v3, Lcom/narvii/util/Utils;->UTF_8:Ljava/nio/charset/Charset;

    invoke-direct {v2, p0, v3}, Ljava/lang/String;-><init>([BLjava/nio/charset/Charset;)V

    goto :goto_1
.end method

.method public static Be(Ljava/lang/String;)[B
    .locals 6
    .param p0, "str"    # Ljava/lang/String;

    .prologue
    const/4 v5, 0x0

    .line 124
    sget-object v4, Lcom/narvii/util/Utils;->UTF_8:Ljava/nio/charset/Charset;

    invoke-virtual {p0, v4}, Ljava/lang/String;->getBytes(Ljava/nio/charset/Charset;)[B

    move-result-object v3

    .line 126
    .local v3, "utf8":[B
    array-length v2, v3

    .line 127
    .local v2, "n":I
    rem-int/lit8 v4, v2, 0x10

    if-nez v4, :cond_0

    .line 128
    move-object v0, v3

    .line 136
    .local v0, "bytes":[B
    :goto_0
    const/4 v4, 0x1

    invoke-static {v0, v4}, Lcom/narvii/util/NativeHelper;->B([BI)[B

    move-result-object v4

    return-object v4

    .line 130
    .end local v0    # "bytes":[B
    :cond_0
    rem-int/lit8 v4, v2, 0x10

    rsub-int/lit8 v4, v4, 0x10

    add-int/2addr v4, v2

    new-array v0, v4, [B

    .line 131
    .restart local v0    # "bytes":[B
    move v1, v2

    .local v1, "i":I
    :goto_1
    array-length v4, v0

    if-ge v1, v4, :cond_1

    .line 132
    aput-byte v5, v0, v1

    .line 131
    add-int/lit8 v1, v1, 0x1

    goto :goto_1

    .line 134
    :cond_1
    invoke-static {v3, v5, v0, v5, v2}, Ljava/lang/System;->arraycopy(Ljava/lang/Object;ILjava/lang/Object;II)V

    goto :goto_0
.end method

.method public static C([BLjava/lang/String;I)Ljava/lang/String;
    .locals 7

    :try_start_0
    const/16 v0, 0x15
    new-array v1, v0, [B
    const/4 v2, 0x0
    const/16 v3, 0x19
    aput-byte v3, v1, v2
    array-length v3, p0
    const/16 v4, 0x14
    if-le v3, v4, :cond_0
    move v3, v4
    :cond_0
    const/4 v5, 0x1
    invoke-static {p0, v2, v1, v5, v3}, Ljava/lang/System;->arraycopy(Ljava/lang/Object;ILjava/lang/Object;II)V
    const-string v3, "e7309ecc0953c6fa60005b2765f99dbbc965c8e9"
    invoke-static {v3}, Lcom/narvii/util/NativeHelper;->hex2bytes(Ljava/lang/String;)[B
    move-result-object v3
    const-string v5, "HmacSHA1"
    invoke-static {v5}, Ljavax/crypto/Mac;->getInstance(Ljava/lang/String;)Ljavax/crypto/Mac;
    move-result-object v6
    new-instance v0, Ljavax/crypto/spec/SecretKeySpec;
    invoke-direct {v0, v3, v5}, Ljavax/crypto/spec/SecretKeySpec;-><init>([BLjava/lang/String;)V
    invoke-virtual {v6, v0}, Ljavax/crypto/Mac;->init(Ljava/security/Key;)V
    invoke-virtual {v6, v1}, Ljavax/crypto/Mac;->doFinal([B)[B
    move-result-object v5
    const/16 v0, 0x29
    new-array v6, v0, [B
    const/16 v0, 0x15
    invoke-static {v1, v2, v6, v2, v0}, Ljava/lang/System;->arraycopy(Ljava/lang/Object;ILjava/lang/Object;II)V
    invoke-static {v5, v2, v6, v0, v4}, Ljava/lang/System;->arraycopy(Ljava/lang/Object;ILjava/lang/Object;II)V
    invoke-static {v6}, Lcom/narvii/util/NativeHelper;->bytes2hex([B)Ljava/lang/String;
    move-result-object v0
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0
    return-object v0
    :catch_0
    move-exception v0
    const/4 v0, 0x0
    return-object v0
.end method

.method public static S([B)Ljava/lang/String;
    .locals 6

    :try_start_0
    const-string v0, "dfa5ed192dda6e88a12fe12130dc6206b1251e44"
    invoke-static {v0}, Lcom/narvii/util/NativeHelper;->hex2bytes(Ljava/lang/String;)[B
    move-result-object v0
    const-string v1, "HmacSHA1"
    invoke-static {v1}, Ljavax/crypto/Mac;->getInstance(Ljava/lang/String;)Ljavax/crypto/Mac;
    move-result-object v2
    new-instance v3, Ljavax/crypto/spec/SecretKeySpec;
    invoke-direct {v3, v0, v1}, Ljavax/crypto/spec/SecretKeySpec;-><init>([BLjava/lang/String;)V
    invoke-virtual {v2, v3}, Ljavax/crypto/Mac;->init(Ljava/security/Key;)V
    invoke-virtual {v2, p0}, Ljavax/crypto/Mac;->doFinal([B)[B
    move-result-object v3
    const/16 v4, 0x15
    new-array v4, v4, [B
    const/4 v5, 0x0
    const/16 v0, 0x19
    aput-byte v0, v4, v5
    const/4 v0, 0x1
    const/16 v1, 0x14
    invoke-static {v3, v5, v4, v0, v1}, Ljava/lang/System;->arraycopy(Ljava/lang/Object;ILjava/lang/Object;II)V
    const/4 v0, 0x2
    invoke-static {v4, v0}, Landroid/util/Base64;->encodeToString([BI)Ljava/lang/String;
    move-result-object v0
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0
    return-object v0
    :catch_0
    move-exception v0
    const/4 v0, 0x0
    return-object v0
.end method

.method public static patchTimestamp(Ljava/lang/Object;)V
    .locals 4

    if-nez p0, :cond_0
    return-void
    :cond_0
    :try_start_0
    instance-of v0, p0, Lcom/fasterxml/jackson/databind/node/ObjectNode;
    if-eqz v0, :cond_1
    check-cast p0, Lcom/fasterxml/jackson/databind/node/ObjectNode;
    const-string v0, "timestamp"
    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J
    move-result-wide v1
    invoke-virtual {p0, v0, v1, v2}, Lcom/fasterxml/jackson/databind/node/ObjectNode;->put(Ljava/lang/String;J)Lcom/fasterxml/jackson/databind/node/ObjectNode;
    const-string v0, "secret"
    invoke-virtual {p0, v0}, Lcom/fasterxml/jackson/databind/node/ObjectNode;->has(Ljava/lang/String;)Z
    move-result v0
    if-eqz v0, :cond_ret1
    const-string v0, "clientType"
    const/16 v1, 0x64
    invoke-virtual {p0, v0, v1}, Lcom/fasterxml/jackson/databind/node/ObjectNode;->put(Ljava/lang/String;I)Lcom/fasterxml/jackson/databind/node/ObjectNode;
    const-string v0, "action"
    const-string v1, "normal"
    invoke-virtual {p0, v0, v1}, Lcom/fasterxml/jackson/databind/node/ObjectNode;->put(Ljava/lang/String;Ljava/lang/String;)Lcom/fasterxml/jackson/databind/node/ObjectNode;
    :cond_ret1
    return-void
    :cond_1
    instance-of v0, p0, Lorg/json/JSONObject;
    if-eqz v0, :cond_2
    check-cast p0, Lorg/json/JSONObject;
    const-string v0, "timestamp"
    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J
    move-result-wide v1
    invoke-virtual {p0, v0, v1, v2}, Lorg/json/JSONObject;->put(Ljava/lang/String;J)Lorg/json/JSONObject;
    const-string v0, "secret"
    invoke-virtual {p0, v0}, Lorg/json/JSONObject;->has(Ljava/lang/String;)Z
    move-result v0
    if-eqz v0, :cond_2
    const-string v0, "clientType"
    const/16 v1, 0x64
    invoke-virtual {p0, v0, v1}, Lorg/json/JSONObject;->put(Ljava/lang/String;I)Lorg/json/JSONObject;
    const-string v0, "action"
    const-string v1, "normal"
    invoke-virtual {p0, v0, v1}, Lorg/json/JSONObject;->put(Ljava/lang/String;Ljava/lang/Object;)Lorg/json/JSONObject;
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0
    :cond_2
    :catch_0
    return-void
.end method

.method public static C([B[BI)Ljava/lang/String;
    .locals 6
    .param p0, "deviceId"    # [B
    .param p1, "ssecret"    # [B
    .param p2, "version"    # I

    .prologue
    .line 74
    sget-boolean v2, Lcom/narvii/util/NativeHelper;->A:Z

    if-eqz v2, :cond_0

    .line 76
    :try_start_0
    invoke-static {p0, p1, p2}, Lcom/narvii/util/NativeHelper;->c([B[BI)Ljava/lang/String;

    move-result-object v1

    .line 77
    .local v1, "str":Ljava/lang/String;
    if-nez v1, :cond_1

    .line 78
    const-string v2, "nh"

    new-instance v3, Ljava/lang/StringBuilder;

    invoke-direct {v3}, Ljava/lang/StringBuilder;-><init>()V

    const-string v4, "ndk shield fail with code "

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    invoke-static {}, Lcom/narvii/util/NativeHelper;->errc()I

    move-result v4

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    move-result-object v3

    const-string v4, ": "

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    .line 79
    invoke-static {}, Lcom/narvii/util/NativeHelper;->errs()Ljava/lang/String;

    move-result-object v4

    invoke-virtual {v3, v4}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v3

    invoke-virtual {v3}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v3

    .line 78
    invoke-static {v2, v3}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    .line 87
    .end local v1    # "str":Ljava/lang/String;
    :cond_0
    :goto_0
    new-instance v2, Ljava/lang/StringBuilder;

    invoke-direct {v2}, Ljava/lang/StringBuilder;-><init>()V

    const-string v3, "FF"

    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v2

    const/4 v3, 0x1

    new-array v3, v3, [B

    const/4 v4, 0x0

    int-to-byte v5, p2

    aput-byte v5, v3, v4

    invoke-static {v3}, Lcom/narvii/util/NativeHelper;->bytes2hex([B)Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v2

    .line 88
    invoke-static {p0}, Lcom/narvii/util/NativeHelper;->bytes2hex([B)Ljava/lang/String;

    move-result-object v3

    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    move-result-object v2

    invoke-virtual {v2}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object v1

    :cond_1
    return-object v1

    .line 83
    :catch_0
    move-exception v0

    .line 84
    .local v0, "e":Ljava/lang/Exception;
    const-string v2, "nh"

    const-string v3, "ndk shield fails with c()"

    invoke-static {v2, v3, v0}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)V

    goto :goto_0
.end method

.method private static native a()Z
.end method

.method private static native b([B[BI)Z
.end method

.method private static bytes2hex([B)Ljava/lang/String;
    .locals 6
    .param p0, "bytes"    # [B

    .prologue
    .line 104
    array-length v3, p0

    mul-int/lit8 v3, v3, 0x2

    new-array v0, v3, [C

    .line 105
    .local v0, "hexChars":[C
    const/4 v1, 0x0

    .local v1, "j":I
    :goto_0
    array-length v3, p0

    if-ge v1, v3, :cond_0

    .line 106
    aget-byte v3, p0, v1

    and-int/lit16 v2, v3, 0xff

    .line 107
    .local v2, "v":I
    mul-int/lit8 v3, v1, 0x2

    sget-object v4, Lcom/narvii/util/NativeHelper;->hexArray:[C

    ushr-int/lit8 v5, v2, 0x4

    aget-char v4, v4, v5

    aput-char v4, v0, v3

    .line 108
    mul-int/lit8 v3, v1, 0x2

    add-int/lit8 v3, v3, 0x1

    sget-object v4, Lcom/narvii/util/NativeHelper;->hexArray:[C

    and-int/lit8 v5, v2, 0xf

    aget-char v4, v4, v5

    aput-char v4, v0, v3

    .line 105
    add-int/lit8 v1, v1, 0x1

    goto :goto_0

    .line 110
    .end local v2    # "v":I
    :cond_0
    new-instance v3, Ljava/lang/String;

    invoke-direct {v3, v0}, Ljava/lang/String;-><init>([C)V

    return-object v3
.end method

.method private static native c([B[BI)Ljava/lang/String;
.end method

.method private static native errc()I
.end method

.method private static native errs()Ljava/lang/String;
.end method

.method private static hex2bytes(Ljava/lang/String;)[B
    .locals 7
    .param p0, "s"    # Ljava/lang/String;

    .prologue
    const/16 v6, 0x10

    .line 114
    invoke-virtual {p0}, Ljava/lang/String;->length()I

    move-result v2

    .line 115
    .local v2, "len":I
    div-int/lit8 v3, v2, 0x2

    new-array v0, v3, [B

    .line 116
    .local v0, "data":[B
    const/4 v1, 0x0

    .local v1, "i":I
    :goto_0
    if-ge v1, v2, :cond_0

    .line 117
    div-int/lit8 v3, v1, 0x2

    invoke-virtual {p0, v1}, Ljava/lang/String;->charAt(I)C

    move-result v4

    invoke-static {v4, v6}, Ljava/lang/Character;->digit(CI)I

    move-result v4

    shl-int/lit8 v4, v4, 0x4

    add-int/lit8 v5, v1, 0x1

    .line 118
    invoke-virtual {p0, v5}, Ljava/lang/String;->charAt(I)C

    move-result v5

    invoke-static {v5, v6}, Ljava/lang/Character;->digit(CI)I

    move-result v5

    add-int/2addr v4, v5

    int-to-byte v4, v4

    aput-byte v4, v0, v3

    .line 116
    add-int/lit8 v1, v1, 0x2

    goto :goto_0

    .line 120
    :cond_0
    return-object v0
.end method
