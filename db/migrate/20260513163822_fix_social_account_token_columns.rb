class FixSocialAccountTokenColumns < ActiveRecord::Migration[8.1]
  # Rails 8 `encrypts :access_token` 는 동일 이름의 컬럼(`access_token`)에 ciphertext 를 저장한다.
  # 기존 스키마에는 `access_token_ciphertext` / `refresh_token_ciphertext` 컬럼만 있었기 때문에
  # encrypts setter 가 silent fail 하여 토큰이 저장되지 않는 잠재 버그가 있었다.
  # 컬럼명을 일치시키고, 기존 ciphertext 데이터가 있다면 보존한다.
  def up
    if column_exists?(:social_accounts, :access_token_ciphertext) && !column_exists?(:social_accounts, :access_token)
      rename_column :social_accounts, :access_token_ciphertext, :access_token
    elsif !column_exists?(:social_accounts, :access_token)
      add_column :social_accounts, :access_token, :text
    end

    if column_exists?(:social_accounts, :refresh_token_ciphertext) && !column_exists?(:social_accounts, :refresh_token)
      rename_column :social_accounts, :refresh_token_ciphertext, :refresh_token
    elsif !column_exists?(:social_accounts, :refresh_token)
      add_column :social_accounts, :refresh_token, :text
    end
  end

  def down
    if column_exists?(:social_accounts, :access_token) && !column_exists?(:social_accounts, :access_token_ciphertext)
      rename_column :social_accounts, :access_token, :access_token_ciphertext
    end
    if column_exists?(:social_accounts, :refresh_token) && !column_exists?(:social_accounts, :refresh_token_ciphertext)
      rename_column :social_accounts, :refresh_token, :refresh_token_ciphertext
    end
  end
end
