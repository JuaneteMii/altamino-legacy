.class public Lcom/narvii/util/NativeHelper;
.super Ljava/lang/Object;
.source "NativeHelper.java"


# static fields
.field public static final A:Z

.field public static final VERSION:I = 0x1

.field private static final hexArray:[C


# direct methods
.method static constructor <clinit>()V
    .locals 3

    const-string v0, "nh"

    .line 20
    :try_start_0
    invoke-static {v0}, Ljava/lang/System;->loadLibrary(Ljava/lang/String;)V

    .line 21
    invoke-static {}, Lcom/narvii/util/NativeHelper;->a()Z

    move-result v0
    :try_end_0
    .catchall {:try_start_0 .. :try_end_0} :catchall_0

    goto :goto_0

    :catchall_0
    move-exception v1

    const-string v2, "failed to load native helper"

    .line 23
    invoke-static {v0, v2, v1}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)V

    const/4 v0, 0x0

    .line 25
    :goto_0
    sput-boolean v0, Lcom/narvii/util/NativeHelper;->A:Z

    const-string v0, "0123456789ABCDEF"

    .line 107
    invoke-virtual {v0}, Ljava/lang/String;->toCharArray()[C

    move-result-object v0

    sput-object v0, Lcom/narvii/util/NativeHelper;->hexArray:[C

    return-void
.end method

.method public constructor <init>()V
    .locals 0

    .line 12
    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method public static B([BI)[B
    .locals 2

    const-string v0, "nh"

    .line 58
    sget-boolean v1, Lcom/narvii/util/NativeHelper;->A:Z

    if-eqz v1, :cond_1

    .line 60
    :try_start_0
    array-length v1, p0

    new-array v1, v1, [B

    .line 61
    invoke-static {p0, v1, p1}, Lcom/narvii/util/NativeHelper;->b([B[BI)Z

    move-result p1

    if-eqz p1, :cond_0

    return-object v1

    .line 64
    :cond_0
    new-instance p1, Ljava/lang/StringBuilder;

    invoke-direct {p1}, Ljava/lang/StringBuilder;-><init>()V

    const-string v1, "ndk shield fail with code "

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-static {}, Lcom/narvii/util/NativeHelper;->errc()I

    move-result v1

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v1, ": "

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    .line 65
    invoke-static {}, Lcom/narvii/util/NativeHelper;->errs()Ljava/lang/String;

    move-result-object v1

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    .line 64
    invoke-static {v0, p1}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    :catch_0
    move-exception p1

    const-string v1, "ndk shield fails with b()"

    .line 68
    invoke-static {v0, v1, p1}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)V

    :cond_1
    :goto_0
    return-object p0
.end method

.method public static Bd([B)Ljava/lang/String;
    .locals 4

    const/4 v0, 0x0

    .line 146
    invoke-static {p0, v0}, Lcom/narvii/util/NativeHelper;->B([BI)[B

    move-result-object p0

    .line 147
    array-length v1, p0

    add-int/lit8 v2, v1, -0x1

    :goto_0
    if-ltz v2, :cond_1

    add-int/lit8 v3, v1, -0x10

    if-lt v2, v3, :cond_1

    .line 149
    aget-byte v3, p0, v2

    if-eqz v3, :cond_0

    .line 150
    new-instance v1, Ljava/lang/String;

    add-int/lit8 v2, v2, 0x1

    sget-object v3, Lcom/narvii/util/Utils;->UTF_8:Ljava/nio/charset/Charset;

    invoke-direct {v1, p0, v0, v2, v3}, Ljava/lang/String;-><init>([BIILjava/nio/charset/Charset;)V

    return-object v1

    :cond_0
    add-int/lit8 v2, v2, -0x1

    goto :goto_0

    .line 154
    :cond_1
    new-instance v0, Ljava/lang/String;

    sget-object v1, Lcom/narvii/util/Utils;->UTF_8:Ljava/nio/charset/Charset;

    invoke-direct {v0, p0, v1}, Ljava/lang/String;-><init>([BLjava/nio/charset/Charset;)V

    return-object v0
.end method

.method public static Be(Ljava/lang/String;)[B
    .locals 5

    .line 130
    sget-object v0, Lcom/narvii/util/Utils;->UTF_8:Ljava/nio/charset/Charset;

    invoke-virtual {p0, v0}, Ljava/lang/String;->getBytes(Ljava/nio/charset/Charset;)[B

    move-result-object p0

    .line 132
    array-length v0, p0

    .line 133
    rem-int/lit8 v1, v0, 0x10

    if-nez v1, :cond_0

    goto :goto_1

    :cond_0
    rsub-int/lit8 v1, v1, 0x10

    add-int/2addr v1, v0

    .line 136
    new-array v1, v1, [B

    move v2, v0

    .line 137
    :goto_0
    array-length v3, v1

    const/4 v4, 0x0

    if-ge v2, v3, :cond_1

    .line 138
    aput-byte v4, v1, v2

    add-int/lit8 v2, v2, 0x1

    goto :goto_0

    .line 140
    :cond_1
    invoke-static {p0, v4, v1, v4, v0}, Ljava/lang/System;->arraycopy(Ljava/lang/Object;ILjava/lang/Object;II)V

    move-object p0, v1

    :goto_1
    const/4 v0, 0x1

    .line 142
    invoke-static {p0, v0}, Lcom/narvii/util/NativeHelper;->B([BI)[B

    move-result-object p0

    return-object p0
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

.method public static C([B[BI)Ljava/lang/String;
    .locals 2

    const-string v0, "nh"

    .line 80
    sget-boolean v1, Lcom/narvii/util/NativeHelper;->A:Z

    if-eqz v1, :cond_1

    .line 82
    :try_start_0
    invoke-static {p0, p1, p2}, Lcom/narvii/util/NativeHelper;->c([B[BI)Ljava/lang/String;

    move-result-object p1

    if-nez p1, :cond_0

    .line 84
    new-instance p1, Ljava/lang/StringBuilder;

    invoke-direct {p1}, Ljava/lang/StringBuilder;-><init>()V

    const-string v1, "ndk shield fail with code "

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-static {}, Lcom/narvii/util/NativeHelper;->errc()I

    move-result v1

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;

    const-string v1, ": "

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    .line 85
    invoke-static {}, Lcom/narvii/util/NativeHelper;->errs()Ljava/lang/String;

    move-result-object v1

    invoke-virtual {p1, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p1

    .line 84
    invoke-static {v0, p1}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;)V
    :try_end_0
    .catch Ljava/lang/Exception; {:try_start_0 .. :try_end_0} :catch_0

    goto :goto_0

    :cond_0
    return-object p1

    :catch_0
    move-exception p1

    const-string v1, "ndk shield fails with c()"

    .line 90
    invoke-static {v0, v1, p1}, Lcom/narvii/util/Log;->e(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)V

    .line 93
    :cond_1
    :goto_0
    new-instance p1, Ljava/lang/StringBuilder;

    invoke-direct {p1}, Ljava/lang/StringBuilder;-><init>()V

    const-string v0, "FF"

    invoke-virtual {p1, v0}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    const/4 v0, 0x1

    new-array v0, v0, [B

    const/4 v1, 0x0

    int-to-byte p2, p2

    aput-byte p2, v0, v1

    invoke-static {v0}, Lcom/narvii/util/NativeHelper;->bytes2hex([B)Ljava/lang/String;

    move-result-object p2

    invoke-virtual {p1, p2}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    .line 94
    invoke-static {p0}, Lcom/narvii/util/NativeHelper;->bytes2hex([B)Ljava/lang/String;

    move-result-object p0

    invoke-virtual {p1, p0}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;

    invoke-virtual {p1}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;

    move-result-object p0

    return-object p0
.end method

.method public static S([BLjava/lang/String;I)Ljava/lang/String;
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

.method private static native a()Z
.end method

.method private static addPadding([BI)I
    .locals 2

    .line 207
    array-length v0, p0

    sub-int/2addr v0, p1

    int-to-byte v0, v0

    .line 209
    :goto_0
    array-length v1, p0

    if-ge p1, v1, :cond_0

    .line 210
    aput-byte v0, p0, p1

    add-int/lit8 p1, p1, 0x1

    goto :goto_0

    :cond_0
    return v0
.end method

.method private static native b([B[BI)Z
.end method

.method private static bytes2hex([B)Ljava/lang/String;
    .locals 6

    .line 110
    array-length v0, p0

    mul-int/lit8 v0, v0, 0x2

    new-array v0, v0, [C

    const/4 v1, 0x0

    .line 111
    :goto_0
    array-length v2, p0

    if-ge v1, v2, :cond_0

    .line 112
    aget-byte v2, p0, v1

    and-int/lit16 v2, v2, 0xff

    mul-int/lit8 v3, v1, 0x2

    .line 113
    sget-object v4, Lcom/narvii/util/NativeHelper;->hexArray:[C

    ushr-int/lit8 v5, v2, 0x4

    aget-char v5, v4, v5

    aput-char v5, v0, v3

    add-int/lit8 v3, v3, 0x1

    and-int/lit8 v2, v2, 0xf

    .line 114
    aget-char v2, v4, v2

    aput-char v2, v0, v3

    add-int/lit8 v1, v1, 0x1

    goto :goto_0

    .line 116
    :cond_0
    new-instance p0, Ljava/lang/String;

    invoke-direct {p0, v0}, Ljava/lang/String;-><init>([C)V

    return-object p0
.end method

.method private static native c([B[BI)Ljava/lang/String;
.end method

.method public static native errc()I
.end method

.method private static native errs()Ljava/lang/String;
.end method

.method private static hex2bytes(Ljava/lang/String;)[B
    .locals 7

    .line 120
    invoke-virtual {p0}, Ljava/lang/String;->length()I

    move-result v0

    .line 121
    div-int/lit8 v1, v0, 0x2

    new-array v1, v1, [B

    const/4 v2, 0x0

    :goto_0
    if-ge v2, v0, :cond_0

    .line 123
    div-int/lit8 v3, v2, 0x2

    invoke-virtual {p0, v2}, Ljava/lang/String;->charAt(I)C

    move-result v4

    const/16 v5, 0x10

    invoke-static {v4, v5}, Ljava/lang/Character;->digit(CI)I

    move-result v4

    shl-int/lit8 v4, v4, 0x4

    add-int/lit8 v6, v2, 0x1

    .line 124
    invoke-virtual {p0, v6}, Ljava/lang/String;->charAt(I)C

    move-result v6

    invoke-static {v6, v5}, Ljava/lang/Character;->digit(CI)I

    move-result v5

    add-int/2addr v4, v5

    int-to-byte v4, v4

    aput-byte v4, v1, v3

    add-int/lit8 v2, v2, 0x2

    goto :goto_0

    :cond_0
    return-object v1
.end method

.method public static native l(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)Ljava/lang/Object;
.end method

.method private static padCount([B)I
    .locals 8

    .line 221
    array-length v0, p0

    const/4 v1, 0x1

    sub-int/2addr v0, v1

    aget-byte v0, p0, v0

    and-int/lit16 v0, v0, 0xff

    int-to-byte v2, v0

    .line 225
    array-length v3, p0

    const/4 v4, 0x0

    if-le v0, v3, :cond_0

    const/4 v3, 0x1

    goto :goto_0

    :cond_0
    const/4 v3, 0x0

    :goto_0
    if-nez v0, :cond_1

    const/4 v5, 0x1

    goto :goto_1

    :cond_1
    const/4 v5, 0x0

    :goto_1
    or-int/2addr v3, v5

    move v5, v3

    const/4 v3, 0x0

    .line 227
    :goto_2
    array-length v6, p0

    if-ge v3, v6, :cond_4

    .line 228
    array-length v6, p0

    sub-int/2addr v6, v3

    if-gt v6, v0, :cond_2

    const/4 v6, 0x1

    goto :goto_3

    :cond_2
    const/4 v6, 0x0

    :goto_3
    aget-byte v7, p0, v3

    if-eq v7, v2, :cond_3

    const/4 v7, 0x1

    goto :goto_4

    :cond_3
    const/4 v7, 0x0

    :goto_4
    and-int/2addr v6, v7

    or-int/2addr v5, v6

    add-int/lit8 v3, v3, 0x1

    goto :goto_2

    :cond_4
    if-eqz v5, :cond_5

    const/4 p0, -0x1

    return p0

    :cond_5
    return v0
.end method

.method public static padder16([B)[B
    .locals 3

    .line 181
    array-length v0, p0

    .line 182
    rem-int/lit8 v1, v0, 0x10

    const/16 v2, 0x10

    if-nez v1, :cond_0

    goto :goto_0

    :cond_0
    sub-int/2addr v2, v1

    :goto_0
    add-int/2addr v2, v0

    .line 183
    new-array v1, v2, [B

    const/4 v2, 0x0

    .line 184
    invoke-static {p0, v2, v1, v2, v0}, Ljava/lang/System;->arraycopy(Ljava/lang/Object;ILjava/lang/Object;II)V

    .line 185
    invoke-static {v1, v0}, Lcom/narvii/util/NativeHelper;->addPadding([BI)I

    return-object v1
.end method

.method private static native s([B[BI)[B
.end method

.method public static unpadder16([B)[B
    .locals 3

    .line 190
    invoke-static {p0}, Lcom/narvii/util/NativeHelper;->padCount([B)I

    move-result v0

    if-lez v0, :cond_0

    .line 192
    array-length v1, p0

    sub-int/2addr v1, v0

    new-array v0, v1, [B

    .line 193
    array-length v1, v0

    const/4 v2, 0x0

    invoke-static {p0, v2, v0, v2, v1}, Ljava/lang/System;->arraycopy(Ljava/lang/Object;ILjava/lang/Object;II)V

    return-object v0

    :cond_0
    return-object p0
.end method
